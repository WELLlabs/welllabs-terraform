# ============================================
# CloudWatch Module - log groups
# ============================================

# Batch conversion job output.
resource "aws_cloudwatch_log_group" "batch" {
  name              = "/${var.project_name}-${var.environment}/batch-conversion"
  retention_in_days = var.retention_days
}

# All CodeBuild projects (one log stream per project).
resource "aws_cloudwatch_log_group" "codebuild" {
  name              = "/${var.project_name}-${var.environment}/codebuild"
  retention_in_days = var.retention_days
}

# EC2 /var/log/syslog (CloudWatch agent).
resource "aws_cloudwatch_log_group" "syslog" {
  name              = "/${var.project_name}-${var.environment}/syslog"
  retention_in_days = var.retention_days

  tags = { Name = "${var.project_name}-${var.environment}-syslog" }
}

# EC2 first-boot log /var/log/cloud-init-output.log (CloudWatch agent).
resource "aws_cloudwatch_log_group" "userdata" {
  name              = "/${var.project_name}-${var.environment}/userdata"
  retention_in_days = var.retention_days

  tags = { Name = "${var.project_name}-${var.environment}-userdata" }
}

# EC2 Docker container logs: backend, email-worker, redis, typesense, titiler (CloudWatch agent).
resource "aws_cloudwatch_log_group" "backend" {
  name              = "/${var.project_name}-${var.environment}/backend"
  retention_in_days = var.retention_days

  tags = { Name = "${var.project_name}-${var.environment}-backend" }
}
