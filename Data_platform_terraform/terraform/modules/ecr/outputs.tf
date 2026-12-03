output "repository_name" {
  value = aws_ecr_repository.conversion.name
}

output "repository_url" {
  value = aws_ecr_repository.conversion.repository_url
}

output "repository_arn" {
  value = aws_ecr_repository.conversion.arn
}
