# ============================================
# Pipeline Module - Variables
# ============================================

variable "project_name" {
  description = "Project name used for naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "region" {
  description = "AWS region"
  type        = string
}

# --- Source ---
variable "codestar_connection_arn" {
  description = "Existing CodeStar/CodeConnections GitHub connection"
  type        = string
}

variable "github_owner" {
  description = "GitHub organisation or user"
  type        = string
}

variable "frontend_github_repo" {
  description = "GitHub repository of the frontend (React app + frontend buildspecs)"
  type        = string
}

variable "backend_github_repo" {
  description = "GitHub repository of the backend (src/api + deployment/)"
  type        = string
}

variable "github_branch" {
  description = "Branch both pipelines deploy from"
  type        = string
}

variable "manual_approval" {
  description = "Add a manual approval stage before Deploy"
  type        = bool
}

variable "frontend_run_tests" {
  description = "Run Jest in the frontend build"
  type        = bool
}

variable "backend_run_tests" {
  description = "Run pytest in the backend build"
  type        = bool
}

# --- Roles ---
variable "codebuild_role_arn" {
  type = string
}

variable "codedeploy_role_arn" {
  type = string
}

variable "codepipeline_role_arn" {
  type = string
}

variable "codepipeline_role_id" {
  type = string
}

# --- Resources the builds use ---
variable "artifacts_bucket_name" {
  type = string
}

variable "artifacts_bucket_arn" {
  type = string
}

variable "codebuild_log_group_name" {
  type = string
}

variable "frontend_bucket_name" {
  type = string
}

variable "cloudfront_distribution_id" {
  type = string
}

variable "site_url" {
  description = "https://<cloudfront domain>, used by the frontend smoke test"
  type        = string
}

variable "conversion_repository_name" {
  type = string
}

variable "conversion_repository_url" {
  type = string
}

variable "batch_job_definition_name" {
  type = string
}

variable "backend_env_secret_name" {
  description = "Secret the BeforeInstall hook turns into the host .env (name only; values never pass through CodeBuild)"
  type        = string
}

variable "codedeploy_tag_value" {
  description = "Value of the CodeDeployTarget tag on the EC2 host"
  type        = string
}
