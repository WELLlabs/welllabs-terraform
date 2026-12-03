# ============================================
# CloudFront Module - Variables
# ============================================

variable "project_name" {
  description = "Project name used for naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "s3_bucket_id" {
  description = "Frontend bucket name"
  type        = string
}

variable "s3_bucket_arn" {
  description = "Frontend bucket ARN"
  type        = string
}

variable "s3_bucket_regional_domain_name" {
  description = "Frontend bucket regional domain name"
  type        = string
}

variable "backend_origin_domain" {
  description = "DNS name of the EC2 host (A record -> Elastic IP); CloudFront cannot use an IP"
  type        = string
}

variable "backend_origin_port" {
  description = "HTTP port of the host Nginx (CloudFront -> EC2 is HTTP until the origin domain + certificate exist)"
  type        = number
  default     = 80
}
