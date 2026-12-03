# ============================================
# Variables
# ============================================

# --- General ---
variable "project_name" {
  description = "Project name; resources are named <project>-<environment>-<resource>"
  type        = string
  default     = "data-platform"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "prod"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

# --- Existing resources (reused, not created) ---
variable "data_bucket_name" {
  description = "Existing app data bucket (S3_BUCKET in .env). Leave unset to create a new one"
  type        = string
  default     = null
}

variable "rds_security_group_id" {
  description = "Existing RDS security group; Terraform adds access from EC2 and Batch. Null = manage it yourself"
  type        = string
  default     = null
}

# --- EC2 ---
variable "ami_id" {
  description = "Your AMI for the EC2 host (Ubuntu; user-data.sh uses apt)"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.large"
}

variable "root_volume_size" {
  description = "EC2 root volume in GiB"
  type        = number
  default     = 60
}

variable "key_pair_name" {
  description = "Name of the EC2 key pair Terraform creates"
  type        = string
}

variable "state_bucket_name" {
  description = "Terraform state bucket; also stores the EC2 .pem. Passed by deploy.sh from backend.tf"
  type        = string
}

variable "my_ip" {
  description = "Your IP for SSH, as a /32 CIDR. Never 0.0.0.0/0"
  type        = string
}

variable "backend_origin_domain" {
  description = "Your origin domain (A record -> ec2_public_ip). Leave unset to use the Elastic IP's AWS DNS name until the domain exists"
  type        = string
  default     = null
}

# --- CI/CD ---
variable "codestar_connection_arn" {
  description = "Existing CodeStar/CodeConnections GitHub connection ARN"
  type        = string
}

variable "github_owner" {
  description = "GitHub organisation or user"
  type        = string
}

variable "frontend_github_repo" {
  description = "GitHub repository of the frontend"
  type        = string
}

variable "backend_github_repo" {
  description = "GitHub repository of the backend"
  type        = string
}

variable "github_branch" {
  description = "Branch both pipelines deploy from"
  type        = string
}

variable "manual_approval" {
  description = "Manual approval before Deploy in both pipelines"
  type        = bool
  default     = true
}

variable "frontend_run_tests" {
  description = "Run Jest in the frontend build"
  type        = bool
  default     = true
}

variable "backend_run_tests" {
  description = "Run pytest in the backend build"
  type        = bool
  default     = true
}

# --- Batch ---
variable "batch_max_vcpus" {
  description = "Max vCPUs of all running conversion jobs together"
  type        = number
  default     = 8
}

variable "batch_vcpu" {
  description = "vCPUs per conversion job"
  type        = number
  default     = 2
}

variable "batch_memory_mib" {
  description = "Memory per conversion job in MiB"
  type        = number
  default     = 4096
}

variable "batch_environment" {
  description = "Non-secret settings for conversion jobs (copy from the host .env). DOMAIN, S3_BUCKET and S3_REGION are set automatically"
  type        = map(string)
}

# --- Logs ---
variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 30
}
