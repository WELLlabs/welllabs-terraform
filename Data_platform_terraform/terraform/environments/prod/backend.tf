# Remote state in the bucket created by ../../deploy.sh (bucket/region/key are also passed by deploy.sh).
# use_lockfile = S3 native state locking (Terraform >= 1.10, no DynamoDB table).
# Fill in bucket and region before `terraform init`.
terraform {
  backend "s3" {
    bucket       = "welllabs-terraform-data-platform"
    key          = "data-platform/prod/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}
