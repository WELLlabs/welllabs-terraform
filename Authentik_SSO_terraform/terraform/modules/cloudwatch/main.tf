# ============================================================
# CloudWatch Module — Log Groups only (syslog, userdata, nginx)
# ============================================================

locals {
  prefix = "/${var.project_name}/${var.environment}"
}

resource "aws_cloudwatch_log_group" "syslog" {
  name              = "${local.prefix}/syslog"
  retention_in_days = 30
}

resource "aws_cloudwatch_log_group" "userdata" {
  name              = "${local.prefix}/userdata"
  retention_in_days = 30
}

resource "aws_cloudwatch_log_group" "nginx" {
  name              = "${local.prefix}/nginx"
  retention_in_days = 30
}

