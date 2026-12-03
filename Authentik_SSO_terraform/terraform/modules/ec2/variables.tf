# ============================================================
# EC2 Module Variables
# ============================================================

variable "log_groups" {
  type        = object({ syslog = string, userdata = string, nginx = string })
  description = "CloudWatch log group names used by the CloudWatch agent"
}

variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "key_pair_name" {
  type = string
}

variable "key_bucket" {
  type        = string
  description = "S3 bucket for the private key copy (the Terraform state bucket)"
}

variable "subnet_id" {
  type        = string
  description = "Subnet ID for the EC2 instance (public subnet, same VPC as RDS)"
}

variable "security_group_id" {
  type = string
}

variable "instance_profile_name" {
  type = string
}

variable "ami_id" {
  type        = string
  description = "AMI ID for the EC2 (Ubuntu 24.04 LTS)"
  default     = ""
}
