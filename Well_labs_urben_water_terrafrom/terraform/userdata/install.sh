#!/bin/bash
# ============================================
# EC2 UserData - Install & Enable Services
# ============================================
#
#  This script runs ONCE when the EC2 instance boots.
#  It installs all required software and enables services.
#
#  Pre-installed in AMI:
#   - Nginx
#   - CodeDeploy Agent
#   - CloudWatch Agent
#
#  Installed by this script:
#   - Python 3.14 + Flask
#   - MongoDB 8.3 (latest)
#   - Node.js 20
#

set -e
export DEBIAN_FRONTEND=noninteractive
exec > /var/log/userdata.log 2>&1

echo "=========================================="
echo "Starting EC2 UserData"
echo "Date: $(date)"
echo "=========================================="

# # 1. Start and enable Nginx
# echo "[1/8] Enabling Nginx..."
# systemctl start nginx
# systemctl enable nginx

# 2. Configure and Start CloudWatch Agent
echo "[2/8] Configuring and Enabling CloudWatch Agent..."

mkdir -p /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.d/
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.d/file_welllabs-urban-water.json << 'CW_CONFIG'
{
  "agent": {
    "run_as_user": "root"
  },
  "metrics": {
    "metrics_collected": {
      "mem": { "measurement": ["mem_used_percent"] },
      "disk": {
        "measurement": ["disk_used_percent"],
        "resources": ["*"]
      }
    },
    "append_dimensions": {
      "InstanceId": "$${aws:InstanceId}"
    }
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/syslog",
            "log_group_name": "/${project_name}-${environment}/syslog",
            "log_stream_name": "syslog"
          },
          {
            "file_path": "/var/log/userdata.log",
            "log_group_name": "/${project_name}-${environment}/userdata",
            "log_stream_name": "userdata"
          },
          {
            "file_path": "/opt/welllabs/logs/backend-access.log",
            "log_group_name": "/${project_name}-${environment}/backend",
            "log_stream_name": "backend-access"
          },
          {
            "file_path": "/opt/welllabs/logs/backend-error.log",
            "log_group_name": "/${project_name}-${environment}/backend",
            "log_stream_name": "backend-error"
          },
          {
            "file_path": "/opt/welllabs/logs/frontend-out.log",
            "log_group_name": "/${project_name}-${environment}/frontend",
            "log_stream_name": "frontend-out"
          },
          {
            "file_path": "/opt/welllabs/logs/frontend-error.log",
            "log_group_name": "/${project_name}-${environment}/frontend",
            "log_stream_name": "frontend-error"
          },
          {
            "file_path": "/var/log/mongodb/mongod.log",
            "log_group_name": "/${project_name}-${environment}/mongodb",
            "log_stream_name": "mongod"
          }
        ]
      }
    }
  }
}
CW_CONFIG

/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.d/file_welllabs-urban-water.json \
  -s

systemctl enable amazon-cloudwatch-agent

# # 3. Start CodeDeploy Agent
# echo "[3/8] Enabling CodeDeploy Agent..."
# systemctl restart codedeploy-agent
# systemctl enable codedeploy-agent

# 4. Stop unattended-upgrades so it doesn't hold the dpkg lock during install
echo "[4/8] Freeing dpkg lock..."
systemctl kill --kill-who=all apt-daily.service         2>/dev/null || true
systemctl kill --kill-who=all apt-daily-upgrade.service 2>/dev/null || true
systemctl stop unattended-upgrades                       2>/dev/null || true

apt-get update -y

# 5. Install Python 3.14 + Flask
echo "[5/8] Installing Python 3.14 + Flask..."
apt-get install -y software-properties-common
add-apt-repository -y ppa:deadsnakes/ppa
apt-get update -y
# python3.14-distutils does NOT exist — use venv only
apt-get install -y python3.14 python3.14-venv python3.14-dev

mkdir -p /opt/welllabs/backend
python3.14 -m venv /opt/welllabs/backend/venv
/opt/welllabs/backend/venv/bin/pip install --upgrade pip
/opt/welllabs/backend/venv/bin/pip install flask gunicorn pymongo python-dotenv boto3

# 6. Install MongoDB 8.3 (latest) — Ubuntu 24.04 (noble)
echo "[6/8] Installing MongoDB 8.3..."
curl -fsSL https://www.mongodb.org/static/pgp/server-8.0.asc \
  | gpg --dearmor -o /usr/share/keyrings/mongodb-server-8.0.gpg

echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-8.0.gpg ] \
https://repo.mongodb.org/apt/ubuntu noble/mongodb-org/8.3 multiverse" \
  | tee /etc/apt/sources.list.d/mongodb-org-8.3.list

apt-get update -y
apt-get install -y mongodb-org

systemctl enable mongod
systemctl start mongod

# 7. Install Node.js 20
echo "[7/8] Installing Node.js 20..."
curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
apt-get install -y nodejs

# 8. Create app directories
echo "[8/8] Creating app directories..."
mkdir -p /opt/welllabs/{releases,shared,logs,current}
chown -R ubuntu:ubuntu /opt/welllabs

echo "=========================================="
echo "EC2 UserData Complete!"
echo "Date: $(date)"
echo "=========================================="