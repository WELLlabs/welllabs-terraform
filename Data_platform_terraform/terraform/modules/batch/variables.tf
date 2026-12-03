# ============================================
# Batch Module - Variables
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
  description = "AWS region (for the log driver)"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for the jobs"
  type        = list(string)
}

variable "security_group_id" {
  description = "Batch security group"
  type        = string
}

variable "max_vcpus" {
  description = "Max vCPUs of all running jobs together (caps cost and RDS connections)"
  type        = number
}

variable "vcpu" {
  description = "vCPUs per job"
  type        = number
}

variable "memory_mib" {
  description = "Memory per job in MiB"
  type        = number
}

variable "image_repository_url" {
  description = "ECR repository of the conversion image"
  type        = string
}

variable "job_role_arn" {
  description = "Role the conversion code runs as"
  type        = string
}

variable "execution_role_arn" {
  description = "Role Batch uses to pull the image, read secrets and write logs"
  type        = string
}

variable "environment_variables" {
  description = "Non-secret settings for the jobs"
  type        = map(string)
}

variable "secret_arn" {
  description = "Secret holding the secret settings (JSON)"
  type        = string
}

variable "secret_keys" {
  description = "Keys read from the secret"
  type        = list(string)
  default     = ["POSTGRES_URL", "SECRET", "EMAIL_GATEWAY_KEY"]
}

variable "log_group_name" {
  description = "Log group for job output"
  type        = string
}
