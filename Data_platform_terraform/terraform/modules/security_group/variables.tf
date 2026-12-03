# ============================================
# Security Group Module - Variables
# ============================================

variable "project_name" {
  description = "Project name used for naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "vpc_id" {
  description = "VPC for the security groups"
  type        = string
}

variable "origin_port" {
  description = "Port of the host Nginx that CloudFront calls (80 = HTTP until the origin domain + certificate exist, then 443)"
  type        = number
  default     = 80
}

variable "my_ip" {
  description = "Your IP for SSH, as a /32 CIDR (e.g. 203.0.113.10/32)"
  type        = string

  validation {
    condition     = can(cidrhost(var.my_ip, 0)) && var.my_ip != "0.0.0.0/0"
    error_message = "my_ip must be a CIDR such as 203.0.113.10/32, never 0.0.0.0/0 (SSH open to the internet)."
  }
}

variable "rds_security_group_id" {
  description = "Existing RDS security group; null = manage RDS access yourself"
  type        = string
  default     = null
}

variable "rds_port" {
  description = "PostgreSQL port"
  type        = number
  default     = 5432
}

variable "allow_batch_to_local_db" {
  description = "Allow the Batch SG to reach a PostgreSQL container on the EC2 host (port 5432). Dev only."
  type        = bool
  default     = false
}
