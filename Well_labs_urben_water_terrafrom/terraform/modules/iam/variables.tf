variable "project_name" {
  description = "Project name used for naming/tagging"
  type        = string
}

variable "environment" {
  description = "Environment name (dev/prod)"
  type        = string
}

variable "bucket_name" {
  description = "Name of the S3 app-data bucket the EC2 role should have full access to"
  type        = string
}

variable "enable_ssm" {
  description = "Attach AmazonSSMManagedInstanceCore policy so you can connect via Session Manager"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Common tags to apply to all IAM resources"
  type        = map(string)
  default     = {}
}
