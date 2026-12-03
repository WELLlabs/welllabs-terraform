output "secret_arn" {
  value = aws_secretsmanager_secret.batch_env.arn
}
output "secret_name" {
  description = "Name of the secret in AWS Secrets Manager"
  value       = aws_secretsmanager_secret.batch_env.name
}

output "backend_env_secret_arn" {
  value = aws_secretsmanager_secret.backend_env.arn
}

output "backend_env_secret_name" {
  value = aws_secretsmanager_secret.backend_env.name
}
