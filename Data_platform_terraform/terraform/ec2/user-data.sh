#!/bin/bash
# First-boot setup for the Data Platform EC2 host (Ubuntu 24.04).
# Terraform template (templatefile): a doubled dollar sign before a brace is a
# shell variable; the three log group names are filled in by Terraform.
#
# Installs, in this order:
#   1. CloudWatch agent            (first, so a failure in any later step is visible in CloudWatch)
#   2. Docker + compose plugin     (runs the app containers)
#   3. Nginx                       (reverse proxy for CloudFront: /api, /titiler)
#   4. PostgreSQL client           (psql only; no database server on the host,
#                                   dev runs PostgreSQL as a Docker container)
#   5. CodeDeploy agent            (runs the deploy hooks)
#   6. AWS CLI v2                  (deploy hooks read .env from Secrets Manager)
# Access is SSH (key pair from Terraform). It does not create .env or the
# Nginx site: each deploy writes .env from Secrets Manager and installs the site.
# Full output: /var/log/cloud-init-output.log (also in the userdata log group).

set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

STEP="start"
trap 'echo "USER-DATA FAILED at step: $STEP (line $LINENO)" >&2' ERR
step() { STEP="$1"; echo "===== $STEP ====="; }

# Ubuntu runs unattended-upgrades on first boot and holds the apt lock;
# wait for it instead of failing.
APT="apt-get -o DPkg::Lock::Timeout=900 -y"
# Retry downloads on a slow or not-yet-ready network.
CURL="curl -fsSL --retry 5 --retry-delay 5 --retry-all-errors"

step "check OS"
. /etc/os-release
[ "$ID" = "ubuntu" ] || { echo "This script needs Ubuntu (found: $ID). Check ami_id." >&2; exit 1; }

# ---- 0. 2 GB swap: small instances (1-2 GB RAM) otherwise freeze on Docker
# builds during deploys or on memory spikes. Disk only; kept across reboots.
step "swap"
if ! swapon --show | grep -q /swapfile; then
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  grep -q '^/swapfile ' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi
sysctl -w vm.swappiness=10
echo 'vm.swappiness=10' > /etc/sysctl.d/99-swap.conf

# ---- 1. CloudWatch agent: metrics + logs to the log groups Terraform created
step "CloudWatch agent"
$CURL "https://amazoncloudwatch-agent.s3.amazonaws.com/ubuntu/amd64/latest/amazon-cloudwatch-agent.deb" -o /tmp/cwa.deb
dpkg -i /tmp/cwa.deb
rm -f /tmp/cwa.deb
cat >/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<'EOF'
{
  "agent": { "metrics_collection_interval": 60, "run_as_user": "root" },
  "metrics": {
    "append_dimensions": { "InstanceId": "$${aws:InstanceId}" },
    "metrics_collected": {
      "mem": { "measurement": ["mem_used_percent"] },
      "disk": { "measurement": ["used_percent"], "resources": ["/"] }
    }
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          { "file_path": "/var/log/syslog", "log_group_name": "${syslog_log_group}", "log_stream_name": "{instance_id}" },
          { "file_path": "/var/log/cloud-init-output.log", "log_group_name": "${userdata_log_group}", "log_stream_name": "{instance_id}" },
          { "file_path": "/var/lib/docker/containers/*/*-json.log", "log_group_name": "${backend_log_group}", "log_stream_name": "{instance_id}" }
        ]
      }
    }
  }
}
EOF
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a fetch-config -m ec2 -s \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

# ---- 2-3. Base packages, Docker, Nginx (ruby is needed by the CodeDeploy agent)
step "apt packages (Docker, Nginx)"
$APT update
$APT install ca-certificates curl gnupg unzip ruby-full wget docker.io docker-compose-v2 nginx
systemctl enable --now docker
docker compose version

# Nginx: remove the default site; the deploy adds conf.d/data-platform.conf
rm -f /etc/nginx/sites-enabled/default
nginx -t
systemctl enable --now nginx

# ---- 4. PostgreSQL client from the PostgreSQL apt repository (PGDG), so psql
# is at least as new as the RDS server version (Ubuntu's own client is older).
step "PostgreSQL client"
install -d -m 0755 /usr/share/keyrings
$CURL https://www.postgresql.org/media/keys/ACCC4CF8.asc | gpg --dearmor --yes -o /usr/share/keyrings/pgdg.gpg
echo "deb [signed-by=/usr/share/keyrings/pgdg.gpg] https://apt.postgresql.org/pub/repos/apt $VERSION_CODENAME-pgdg main" \
  >/etc/apt/sources.list.d/pgdg.list
$APT update
$APT install postgresql-client
psql --version

# The AMI ships a PostgreSQL/PostGIS server on port 5432; the app's database is
# the "db" container, which needs that port. Stop and disable the host server.
if systemctl cat postgresql.service >/dev/null 2>&1; then
  systemctl disable --now postgresql
fi

# ---- 5. CodeDeploy agent, from the regional AWS bucket
step "CodeDeploy agent"
IMDS_TOKEN="$($CURL -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 300')"
REGION="$($CURL -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" http://169.254.169.254/latest/meta-data/placement/region)"
$CURL "https://aws-codedeploy-$REGION.s3.$REGION.amazonaws.com/latest/install" -o /tmp/codedeploy-install
chmod +x /tmp/codedeploy-install
/tmp/codedeploy-install auto
rm -f /tmp/codedeploy-install
systemctl enable --now codedeploy-agent
systemctl is-active codedeploy-agent

# ---- 6. AWS CLI v2
step "AWS CLI v2"
$CURL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o /tmp/awscliv2.zip
unzip -q -o /tmp/awscliv2.zip -d /tmp
/tmp/aws/install --update
rm -rf /tmp/aws /tmp/awscliv2.zip
aws --version

# ---- Application directory used by the CodeDeploy hooks (.env goes here, created by hand)
step "app directory"
mkdir -p /opt/data-platform
chmod 750 /opt/data-platform

echo "===== USER-DATA COMPLETED ====="
