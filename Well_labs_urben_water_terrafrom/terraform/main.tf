# ============================================
# Root Module — EC2 + S3 + CloudWatch
# No CI/CD pipeline — manual code deployment
# ============================================

# ---- Data sources for default VPC ----
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# ============================================================
# 1. SECURITY GROUP
# ============================================================
module "security_group" {
  source = "./modules/security_group"

  project_name = var.project_name
  environment  = var.environment
  vpc_id       = data.aws_vpc.default.id
  my_ip        = var.my_ip
}

# ============================================================
# 2. IAM — EC2 role with S3 + CloudWatch Agent + SSM access
# ============================================================
module "iam" {
  source = "./modules/iam"

  project_name = var.project_name
  environment  = var.environment
  # Bucket name must match what the S3 module creates
  bucket_name  = "${var.project_name}-${var.environment}-bucket"
  enable_ssm   = true

  tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# ============================================================
# 3. S3 — App data bucket
# ============================================================
module "s3" {
  source = "./modules/s3"

  project_name = var.project_name
  environment  = var.environment

  depends_on = [module.iam]
}

# ============================================================
# 4. CLOUDWATCH — Log groups only
# ============================================================
module "cloudwatch" {
  source = "./modules/cloudwatch"

  project_name       = var.project_name
  environment        = var.environment
  log_retention_days = var.log_retention_days

  tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# ============================================================
# 5. EC2 — Public instance in default VPC
# ============================================================
module "ec2" {
  source = "./modules/ec2"

  project_name          = var.project_name
  environment           = var.environment
  instance_type         = var.instance_type
  key_pair_name         = var.key_pair_name
  subnet_id             = data.aws_subnets.default.ids[0]
  security_group_id     = module.security_group.sg_id
  instance_profile_name = module.iam.instance_profile_name
  ami_id                = var.ami_id

  depends_on = [module.security_group, module.iam]
}
# ============================================================
# 6. CLOUDFRONT — CDN in front of S3 bucket
# ============================================================
module "cloudfront" {
  source = "./modules/cloudfront"

  project_name                   = var.project_name
  environment                    = var.environment
  s3_bucket_id                   = module.s3.well_labs_bucket_name
  s3_bucket_arn                  = module.s3.bucket_arn
  s3_bucket_regional_domain_name = module.s3.well_labs_bucket_regional_domain_name

  depends_on = [module.s3]
}

# 7. Store SSH key .pem in S3 state bucket
resource "aws_s3_object" "ssh_private_key" {
  bucket  = "${var.project_name}-terraform-state"
  key     = "Infra/${var.key_pair_name}.pem"
  content = module.ec2.private_key_pem
}