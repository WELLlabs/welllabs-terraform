# ============================================
# EC2 Module - Variables
# ============================================

variable "project_name" {
  description = "Project name used for naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "key_pair_name" {
  description = "Name of the EC2 key pair Terraform creates"
  type        = string
}

variable "key_bucket" {
  description = "State bucket where the private key (.pem) is stored"
  type        = string
}

variable "ami_id" {
  description = "AMI for the instance (Ubuntu; user-data.sh uses apt)"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
}

variable "root_volume_size" {
  description = "Root volume size in GiB (Docker images + Typesense data)"
  type        = number
}

variable "subnet_id" {
  description = "Public subnet for the instance"
  type        = string
}

variable "security_group_id" {
  description = "EC2 security group"
  type        = string
}

variable "instance_profile_name" {
  description = "IAM instance profile"
  type        = string
}

variable "user_data" {
  description = "First-boot script"
  type        = string
}

variable "codedeploy_tag_value" {
  description = "Value of the CodeDeployTarget tag"
  type        = string
}
