# ============================================================
# Backend Configuration
# Stores terraform state remotely in S3 bucket
# ============================================================

terraform {
  backend "s3" {
    bucket       = "welllabs-terraform-authentik-state"
    key          = "authentik/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true # S3-native state locking (Terraform >= 1.10)
    # key is overridden per environment by deploy.sh:
    #   -backend-config="key=authentik/<env>/terraform.tfstate"
  }
}
