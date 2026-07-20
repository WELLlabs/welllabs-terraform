# ============================================
# CloudWatch Module — Log Groups Only
# ============================================

resource "aws_cloudwatch_log_group" "userdata" {
  name              = "/${var.project_name}-${var.environment}/userdata"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-userdata-logs"
  })
}

resource "aws_cloudwatch_log_group" "syslog" {
  name              = "/${var.project_name}-${var.environment}/syslog"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-syslog"
  })
}

resource "aws_cloudwatch_log_group" "backend" {
  name              = "/${var.project_name}-${var.environment}/backend"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-backend-logs"
  })
}

resource "aws_cloudwatch_log_group" "frontend" {
  name              = "/${var.project_name}-${var.environment}/frontend"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-frontend-logs"
  })
}
resource "aws_cloudwatch_log_group" "mongodb" {
  name              = "/${var.project_name}-${var.environment}/mongodb"
  retention_in_days = var.log_retention_days

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-mongodb-logs"
  })
}

