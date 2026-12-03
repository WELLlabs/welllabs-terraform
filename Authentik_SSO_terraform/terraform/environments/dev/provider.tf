# ============================================================
# Provider Configuration
# ============================================================

terraform {
  required_version = ">= 1.10.0" # needed for S3 use_lockfile

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      Service     = "Authentik-SSO"
      ManagedBy   = "Terraform"
      created_by  = "MeyiCloud"
      aws-apn-id  = "pc:eyl8vo7kcwv8k9qctzbathhiq"
    }
  }
}
