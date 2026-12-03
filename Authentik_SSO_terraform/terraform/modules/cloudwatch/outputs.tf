output "log_groups" {
  description = "CloudWatch log group names"
  value = {
    syslog   = aws_cloudwatch_log_group.syslog.name
    userdata = aws_cloudwatch_log_group.userdata.name
    nginx    = aws_cloudwatch_log_group.nginx.name
  }
}

