# ============================================
# CloudWatch Module - Outputs
# ============================================

output "batch_log_group_name" {
  value = aws_cloudwatch_log_group.batch.name
}

output "batch_log_group_arn" {
  value = aws_cloudwatch_log_group.batch.arn
}

output "codebuild_log_group_name" {
  value = aws_cloudwatch_log_group.codebuild.name
}

output "codebuild_log_group_arn" {
  value = aws_cloudwatch_log_group.codebuild.arn
}

output "syslog_log_group" {
  description = "CloudWatch log group for system logs"
  value       = aws_cloudwatch_log_group.syslog.name
}

output "userdata_log_group" {
  description = "CloudWatch log group for userdata logs"
  value       = aws_cloudwatch_log_group.userdata.name
}

output "backend_log_group" {
  description = "CloudWatch log group for the EC2 container logs"
  value       = aws_cloudwatch_log_group.backend.name
}

# Log groups the EC2 CloudWatch agent writes to.
output "ec2_log_group_arns" {
  value = [
    aws_cloudwatch_log_group.syslog.arn,
    aws_cloudwatch_log_group.userdata.arn,
    aws_cloudwatch_log_group.backend.arn,
  ]
}
