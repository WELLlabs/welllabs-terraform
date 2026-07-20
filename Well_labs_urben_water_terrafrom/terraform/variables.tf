# ============================================
# Root Variables — No-Pipeline Deployment
# ============================================

variable "aws_region" {
  type        = string
  description = "AWS region to deploy into"
}

variable "project_name" {
  type        = string
  description = "Name of the project (used for naming/tagging all resources)"
}

variable "environment" {
  type        = string
  description = "Deployment environment (dev / prod)"
}

# ---- EC2 ----
variable "instance_type" {
  type        = string
  description = "EC2 instance type"
  default     = "t3.medium"
}

variable "key_pair_name" {
  type        = string
  description = "Name of the SSH key pair (Terraform will create this)"
}

variable "my_ip" {
  type        = string
  description = "Your IP address in CIDR notation (e.g. 1.2.3.4/32) allowed for SSH access"
}

variable "ami_id" {
  type        = string
  description = "Golden AMI ID (e.g. ami-040f82226fdec1256). This AMI should be pre-baked with your stack."
}


# ---- App ports (used in output URLs) ----
variable "backend_port" {
  type        = number
  description = "Port the Flask/gunicorn backend listens on"
  default     = 5000
}

variable "frontend_port" {
  type        = number
  description = "Port the JavaScript frontend is served on"
  default     = 3000
}

# ---- CloudWatch ----
variable "log_retention_days" {
  type        = number
  description = "CloudWatch log group retention in days"
  default     = 30
}
