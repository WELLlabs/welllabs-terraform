# ============================================
# EC2 Module
# ============================================


# Generate SSH Key Pair via Terraform (break-glass access; primary access is SSM)
resource "tls_private_key" "ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "generated_key" {
  key_name   = var.key_pair_name
  public_key = tls_private_key.ssh_key.public_key_openssh

  tags = {
    Name = "${var.project_name}-${var.environment}-key-pair"
  }
}

# Copy of the private key in the state bucket (private, SSE-S3 encrypted)
resource "aws_s3_object" "ssh_private_key" {
  bucket                 = var.key_bucket
  key                    = "authentik/${var.environment}/keys/${var.key_pair_name}.pem"
  content                = tls_private_key.ssh_key.private_key_pem
  content_type           = "application/x-pem-file"
  server_side_encryption = "AES256"
}

# EC2 Instance
resource "aws_instance" "app_server" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.generated_key.key_name
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.security_group_id]
  iam_instance_profile   = var.instance_profile_name

  # Userdata: swap, host Nginx + Certbot, Docker, CloudWatch agent, /opt/app + compose up
  # (file contents below contain no secrets)
  user_data = templatefile("${path.module}/../../ec2/user-data.sh", {
    syslog_log_group   = var.log_groups.syslog
    userdata_log_group = var.log_groups.userdata
    nginx_log_group    = var.log_groups.nginx
    nginx_conf         = file("${path.module}/../../../nginx/authentik.conf")
    compose_yml        = file("${path.module}/../../../docker/compose.yml")
    env_example        = file("${path.module}/../../../docker/.env.example")
  })

  # Enforce IMDSv2 (blocks SSRF-style credential theft via IMDSv1)
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_size           = 30
    volume_type           = "gp3"
    delete_on_termination = true
    encrypted             = true

    tags = {
      Name = "${var.project_name}-${var.environment}-root-volume"
    }
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-app-server"
  }

  # Userdata runs only on first boot — later edits to docker/, nginx/ or
  # userdata files are applied on the instance manually, not via Terraform.
  lifecycle {
    ignore_changes = [user_data]
  }
}

# Elastic IP - Static public IP for auth.welllabs.org DNS A record
resource "aws_eip" "app_eip" {
  instance = aws_instance.app_server.id
  domain   = "vpc"

  tags = {
    Name = "${var.project_name}-${var.environment}-eip"
  }
}
