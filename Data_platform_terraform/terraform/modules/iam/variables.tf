# ============================================
# IAM Module - Variables
# ============================================

variable "project_name" {
  description = "Project name used for naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "region" {
  description = "AWS region"
  type        = string
}

variable "data_bucket_name" {
  description = "Existing S3 bucket with the app's dataset files"
  type        = string
}

variable "artifacts_bucket_arn" {
  description = "Pipeline artifacts bucket"
  type        = string
}

variable "frontend_bucket_arn" {
  description = "Frontend bucket"
  type        = string
}

variable "cloudfront_distribution_arn" {
  description = "CloudFront distribution (for cache invalidation)"
  type        = string
}

variable "ecr_repository_arn" {
  description = "Conversion image repository"
  type        = string
}

variable "batch_log_group_arn" {
  description = "Batch job log group"
  type        = string
}

variable "ec2_log_group_arns" {
  description = "Log groups the EC2 CloudWatch agent writes to"
  type        = list(string)
}

variable "codebuild_log_group_arn" {
  description = "CodeBuild log group"
  type        = string
}

variable "batch_secret_arn" {
  description = "Secret read by Batch jobs"
  type        = string
}

variable "backend_env_secret_arn" {
  description = "Secret holding the backend .env, read by the EC2 role"
  type        = string
}
