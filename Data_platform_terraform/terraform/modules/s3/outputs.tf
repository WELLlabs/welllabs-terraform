output "frontend_bucket_name" {
  value = aws_s3_bucket.this["frontend"].id
}

output "frontend_bucket_arn" {
  value = aws_s3_bucket.this["frontend"].arn
}

output "frontend_bucket_regional_domain_name" {
  value = aws_s3_bucket.this["frontend"].bucket_regional_domain_name
}

output "artifacts_bucket_name" {
  value = aws_s3_bucket.this["artifacts"].id
}

output "artifacts_bucket_arn" {
  value = aws_s3_bucket.this["artifacts"].arn
}

output "data_bucket_name" {
  value = local.data_bucket_name
}
