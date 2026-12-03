# ============================================================
# Root variables.tf — Authentik SSO on Default VPC
# ============================================================

variable "aws_region" {
  type        = string
  description = "AWS region"
  default     = "ap-south-1"
}

variable "project_name" {
  type        = string
  description = "Project name prefix for all resources"
  default     = "welllabs-authentik"
}

variable "environment" {
  type        = string
  description = "Deployment environment (dev / prod)"
  default     = "prod"

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

# --- EC2 Configuration ---
variable "instance_type" {
  type        = string
  description = "EC2 instance type (t3.micro with 2GB swap auto-configured)"
  default     = "t3.micro"
}

variable "key_pair_name" {
  type        = string
  description = "EC2 Key Pair name"
  default     = "welllabs-authentik-key"
}

variable "key_bucket" {
  type        = string
  description = "S3 bucket for the private key copy. deploy.sh passes the state bucket from backend.tf."
}

variable "my_ip" {
  type        = string
  description = "Admin IP in CIDR for SSH (e.g. 203.0.113.10/32). Empty = no SSH rule; use SSM Session Manager."
  default     = ""

  validation {
    condition     = var.my_ip == "" || can(cidrhost(var.my_ip, 0))
    error_message = "my_ip must be empty or a valid CIDR (e.g. x.x.x.x/32 or 0.0.0.0/0)."
  }
}

variable "ami_id" {
  type        = string
  description = "AMI ID for the EC2 (Ubuntu 24.04 LTS). Must be set in tfvars."
  default     = ""
}

# --- Network (must be the same VPC as the existing RDS) ---
variable "vpc_id" {
  type        = string
  description = "VPC for the EC2. Empty = default VPC."
  default     = ""
}

variable "subnet_id" {
  type        = string
  description = "PUBLIC subnet for the EC2. Empty = first default subnet of the default VPC. Required when vpc_id is set."
  default     = ""

  validation {
    condition     = var.vpc_id == "" || var.subnet_id != ""
    error_message = "subnet_id (a public subnet) is required when vpc_id is set."
  }
}
