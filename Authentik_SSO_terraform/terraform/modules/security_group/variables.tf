variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "vpc_id" {
  type        = string
  description = "VPC ID (default VPC)"
}

variable "my_ip" {
  type        = string
  description = "CIDR for SSH access e.g. 203.0.113.10/32. Empty = no SSH rule (use SSM)."
  default     = ""
}
