variable "project_name" {
  description = "Project name used for naming/tagging"
  type        = string
}

variable "environment" {
  description = "Environment name (dev/prod)"
  type        = string
}

variable "log_retention_days" {
  description = "Number of days to retain log events before expiry"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
