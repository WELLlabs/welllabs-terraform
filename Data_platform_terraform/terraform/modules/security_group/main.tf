# ============================================
# Security Group Module
# ============================================

# CloudFront origin-facing IP ranges (AWS managed prefix list).
data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

# ---- 1. EC2 (host Nginx) ----
resource "aws_security_group" "ec2" {
  name        = "${var.project_name}-${var.environment}-ec2-sg"
  # Kept unchanged: a new description forces SG replacement (fails while EC2 uses it).
  description = "Data Platform EC2: HTTPS from CloudFront, SSH from allowed IPs"
  vpc_id      = var.vpc_id

  # CloudFront origin-facing ranges only; the port is never open to the internet.
  ingress {
    description     = "Nginx from CloudFront"
    from_port       = var.origin_port
    to_port         = var.origin_port
    protocol        = "tcp"
    prefix_list_ids = [data.aws_ec2_managed_prefix_list.cloudfront.id]
  }

  # Dev only: Batch conversion jobs reach the PostgreSQL container on this host.
  dynamic "ingress" {
    for_each = var.allow_batch_to_local_db ? [1] : []
    content {
      description     = "PostgreSQL container from Batch jobs"
      from_port       = 5432
      to_port         = 5432
      protocol        = "tcp"
      security_groups = [aws_security_group.batch.id]
    }
  }

  ingress {
    description = "SSH from allowed IPs only"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.project_name}-${var.environment}-ec2-sg" }
}

# ---- 2. BATCH (conversion jobs) ----
resource "aws_security_group" "batch" {
  name        = "${var.project_name}-${var.environment}-batch-sg"
  description = "Data Platform Batch jobs: outbound only"
  vpc_id      = var.vpc_id

  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.project_name}-${var.environment}-batch-sg" }
}

# ---- 3. RDS access (added to the EXISTING RDS security group, only if given) ----
resource "aws_vpc_security_group_ingress_rule" "rds" {
  for_each = var.rds_security_group_id != null ? {
    ec2   = aws_security_group.ec2.id
    batch = aws_security_group.batch.id
  } : {}

  security_group_id            = var.rds_security_group_id
  description                  = "${var.project_name}-${var.environment} ${each.key}"
  referenced_security_group_id = each.value
  from_port                    = var.rds_port
  to_port                      = var.rds_port
  ip_protocol                  = "tcp"
}
