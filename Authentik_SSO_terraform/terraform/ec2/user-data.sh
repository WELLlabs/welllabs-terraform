#!/bin/bash
# ==============================================================================
# EC2 User Data – Authentik host (Ubuntu 24.04, first boot only)
# Terraform template (modules/ec2 templatefile). Write a literal $ + { as $${.
# Inputs: nginx/authentik.conf, docker/compose.yml, docker/.env.example, log groups
# Steps: swap, nginx+certbot, docker, cloudwatch agent, /opt/app, compose up, verify
# Log: /var/log/user-data.log | Results: grep VERIFY /var/log/user-data.log
# ==============================================================================
set -euxo pipefail
exec > >(tee /var/log/user-data.log | logger -t user-data -s 2>/dev/console) 2>&1
export DEBIAN_FRONTEND=noninteractive
export HOME=/root

# ---------------------------------------------------------------------------
# 1. SWAP
# ---------------------------------------------------------------------------
if [ ! -f /swapfile ]; then
  fallocate -l 2G /swapfile || dd if=/dev/zero of=/swapfile bs=1M count=2048
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
  echo 'vm.swappiness=10' > /etc/sysctl.d/99-swap.conf
  sysctl -p /etc/sysctl.d/99-swap.conf
fi

# ---------------------------------------------------------------------------
# 2. PACKAGES + NGINX + CERTBOT
# ---------------------------------------------------------------------------
APT="apt-get -o DPkg::Lock::Timeout=600"
$APT update -y
$APT install -y ca-certificates curl gnupg wget openssl nginx certbot python3-certbot-nginx

# Site config from nginx/authentik.conf (HTTP only; certbot --nginx adds HTTPS later)
cat << 'NGINX_EOF' > /etc/nginx/sites-available/authentik.conf
${nginx_conf}
NGINX_EOF

ln -sf /etc/nginx/sites-available/authentik.conf /etc/nginx/sites-enabled/authentik.conf
rm -f /etc/nginx/sites-enabled/default
systemctl enable nginx
if nginx -t; then
  systemctl reload nginx || systemctl restart nginx || echo "WARN: nginx reload failed"
else
  echo "WARN: nginx -t failed. Continuing so Docker still installs."
fi

# ---------------------------------------------------------------------------
# 3. DOCKER ENGINE + COMPOSE v2
# ---------------------------------------------------------------------------
CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")
ARCH=$(dpkg --print-architecture)
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg
echo "deb [arch=$ARCH signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $CODENAME stable" \
  > /etc/apt/sources.list.d/docker.list
$APT update -y
$APT install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
systemctl enable --now docker
usermod -aG docker ubuntu
docker --version
docker compose version

# ---------------------------------------------------------------------------
# 4. CLOUDWATCH AGENT (log groups created by Terraform)
# ---------------------------------------------------------------------------
wget -q "https://s3.amazonaws.com/amazoncloudwatch-agent/ubuntu/$ARCH/latest/amazon-cloudwatch-agent.deb"
dpkg -i amazon-cloudwatch-agent.deb
rm -f amazon-cloudwatch-agent.deb

cat << 'CW_EOF' > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json
{
  "agent": { "metrics_collection_interval": 60, "run_as_user": "root" },
  "metrics": {
    "append_dimensions": { "InstanceId": "$${aws:InstanceId}" },
    "metrics_collected": {
      "mem":  { "measurement": ["mem_used_percent"] },
      "swap": { "measurement": ["swap_used_percent"] },
      "disk": { "measurement": ["used_percent"], "resources": ["/"] }
    }
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          { "file_path": "/var/log/syslog",               "log_group_name": "${syslog_log_group}",   "log_stream_name": "{instance_id}" },
          { "file_path": "/var/log/user-data.log",        "log_group_name": "${userdata_log_group}", "log_stream_name": "{instance_id}" },
          { "file_path": "/var/log/nginx/access.log",     "log_group_name": "${nginx_log_group}",    "log_stream_name": "{instance_id}/access" },
          { "file_path": "/var/log/nginx/error.log",      "log_group_name": "${nginx_log_group}",    "log_stream_name": "{instance_id}/error" }
        ]
      }
    }
  }
}
CW_EOF

/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config -m ec2 -s \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json \
  || echo "WARN: cloudwatch agent failed to start (IAM instance profile / log groups?)"

# ---------------------------------------------------------------------------
# 5. /opt/app  (compose.yml + .env)
# ---------------------------------------------------------------------------
mkdir -p /opt/app/{data,media,certs,custom-templates}

# Quoted heredocs: compose variables are resolved by docker compose, not bash.
cat << 'COMPOSE_EOF' > /opt/app/compose.yml
${compose_yml}
COMPOSE_EOF

# Placeholder .env from docker/.env.example. Real DB details + secret key are
# filled in manually on the server, then: cd /opt/app && docker compose up -d
cat << 'ENV_EOF' > /opt/app/.env
${env_example}
ENV_EOF
chmod 600 /opt/app/.env

chown -R ubuntu:ubuntu /opt/app
chown -R 1000:1000 /opt/app/data /opt/app/media /opt/app/certs /opt/app/custom-templates

# ---------------------------------------------------------------------------
# 6. START STACK + VERIFY (read-only checks, never fail the boot)
# ---------------------------------------------------------------------------
cd /opt/app
for i in 1 2 3; do docker compose pull && break || sleep 15; done || echo "WARN: image pull failed"
docker compose up -d || echo "WARN: docker compose up failed (check image pull / .env)"

sleep 20
docker compose ps -a || true
# DB creds are added after deploy, so skip the health check while .env has placeholders
if grep -Eq '^[^#]*CHANGE_ME' /opt/app/.env; then
  echo "VERIFY: health check skipped - /opt/app/.env still has CHANGE_ME placeholders (expected on first boot)"
elif curl -fsS --max-time 5 http://127.0.0.1:9000/-/health/live/; then
  echo "VERIFY: authentik live"
else
  echo "VERIFY: authentik not live yet - check: cd /opt/app && docker compose logs server"
fi

echo "=== Next (manual): edit /opt/app/.env (secret key + RDS details) -> docker compose up -d -> certbot --nginx -d YOUR_DOMAIN ==="
