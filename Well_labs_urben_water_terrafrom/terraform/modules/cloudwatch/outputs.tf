output "log_group_userdata" {
  description = "CloudWatch log group for user-data bootstrap logs"
  value       = aws_cloudwatch_log_group.userdata.name
}

output "log_group_syslog" {
  description = "CloudWatch log group for system syslog"
  value       = aws_cloudwatch_log_group.syslog.name
}

output "log_group_backend" {
  description = "CloudWatch log group for backend logs"
  value       = aws_cloudwatch_log_group.backend.name
}

output "log_group_frontend" {
  description = "CloudWatch log group for frontend logs"
  value       = aws_cloudwatch_log_group.frontend.name
}
