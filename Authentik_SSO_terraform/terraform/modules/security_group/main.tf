# ============================================================
# Module: security_group
# - EC2 SG: HTTP (80), HTTPS (443) public for Nginx / Let's Encrypt
# - SSH (22) only when my_ip is set (admin access is via SSM by default)
# ============================================================

resource "aws_security_group" "ec2_sg" {
  name        = "${var.project_name}-${var.environment}-sg"
  description = "Authentik EC2 - HTTP, HTTPS, optional SSH"
  vpc_id      = var.vpc_id



  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  dynamic "ingress" {
    for_each = var.my_ip != "" ? [var.my_ip] : []
    content {
      description = "SSH from admin IP only"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  egress {
    description = "Outbound for Docker images, OS updates, ACME, Google OAuth, RDS"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-sg"
  }
}

# NOTE: RDS is NOT managed here. Allow 5432 from this SG (output
# ec2_security_group_id) on the existing RDS security group manually.
