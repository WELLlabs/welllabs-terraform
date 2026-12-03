# ============================================
# EC2 Module - app host (Docker Compose + host Nginx)
# Access: SSH with a Terraform-generated key (port 22 limited to my_ip).
# ============================================

# SSH key pair. The private key is kept in the Terraform state, as a .pem in
# the state bucket (private, encrypted), and deploy.sh copies it to ~/.ssh.
resource "tls_private_key" "ssh" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "ssh" {
  key_name   = var.key_pair_name
  public_key = tls_private_key.ssh.public_key_openssh

  tags = { Name = var.key_pair_name }
}

# Copy of the private key in the state bucket.
resource "aws_s3_object" "ssh_private_key" {
  bucket                 = var.key_bucket
  key                    = "${var.project_name}/${var.environment}/${var.key_pair_name}.pem"
  content                = tls_private_key.ssh.private_key_pem
  server_side_encryption = "AES256"
}

resource "aws_instance" "app" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.ssh.key_name
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.security_group_id]
  iam_instance_profile   = var.instance_profile_name
  user_data              = var.user_data

  # IMDSv2 only; hop limit 2 so containers can use the instance role.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size           = var.root_volume_size
    volume_type           = "gp3"
    delete_on_termination = true
    encrypted             = true
  }

  # Editing user-data later must not replace the running server.
  lifecycle {
    ignore_changes = [user_data]
  }

  tags = {
    Name             = "${var.project_name}-${var.environment}-app"
    CodeDeployTarget = var.codedeploy_tag_value # CodeDeploy finds the host by this tag
  }
}

# Elastic IP - static public IP that survives reboots (origin DNS + SSH).
resource "aws_eip" "app" {
  instance = aws_instance.app.id
  domain   = "vpc"
  tags     = { Name = "${var.project_name}-${var.environment}-app-eip" }
}
