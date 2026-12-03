# ============================================
# S3 Module - Variables
# ============================================

variable "project_name" {
  description = "Project name used for naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "artifact_retention_days" {
  description = "Days pipeline artifacts are kept"
  type        = number
  default     = 30
}

variable "data_bucket_name" {
  description = "Existing app data bucket; null = create a new one"
  type        = string
  default     = null
}

variable "data_cors_allowed_origins" {
  description = "Site origins allowed to upload to the new data bucket"
  type        = list(string)
}
