# ============================================
# Data Platform - one environment
#   Frontend : GitHub -> CodePipeline -> CodeBuild -> S3 -> CloudFront
#   Backend  : GitHub -> CodePipeline -> CodeBuild -> CodeDeploy (EC2) -> UpdateBatch
#   Convert  : AWS Batch (Fargate)
# Reused, not created: default VPC/subnets, RDS, data S3 bucket.
# ============================================

locals {
  tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
    created_by  = "MeyiCloud"
    aws-apn-id  = "pc:eyl8vo7kcwv8k9qctzbathhiq"
  }

  codedeploy_tag_value = "${var.project_name}-${var.environment}-backend"
}

# Default VPC and its subnets
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# Public subnets only (auto-assign public IP). The default VPC also has private
# subnets with no internet route; Batch jobs there cannot reach ECR or Secrets Manager.
data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "map-public-ip-on-launch"
    values = ["true"]
  }
}

# 1. SECURITY GROUPS
module "security_group" {
  source = "../../modules/security_group"

  project_name          = var.project_name
  environment           = var.environment
  vpc_id                = data.aws_vpc.default.id
  my_ip                 = var.my_ip
  rds_security_group_id = var.rds_security_group_id

  # Dev runs PostgreSQL as a container on EC2 (no RDS); Batch jobs connect to it.
  allow_batch_to_local_db = true
}

# 2. S3 (frontend + pipeline artifacts)
module "s3" {
  source = "../../modules/s3"

  project_name              = var.project_name
  environment               = var.environment
  data_bucket_name          = var.data_bucket_name
  data_cors_allowed_origins = ["https://${module.cloudfront.domain_name}"]
}

# 3. CLOUDFRONT
module "cloudfront" {
  source = "../../modules/cloudfront"

  project_name                   = var.project_name
  environment                    = var.environment
  s3_bucket_id                   = module.s3.frontend_bucket_name
  s3_bucket_arn                  = module.s3.frontend_bucket_arn
  s3_bucket_regional_domain_name = module.s3.frontend_bucket_regional_domain_name
  # Your origin domain once DNS is set up; until then the Elastic IP's AWS DNS name.
  backend_origin_domain = coalesce(var.backend_origin_domain, module.ec2.public_dns)
}

# 4. ECR (conversion image)
module "ecr" {
  source = "../../modules/ecr"

  project_name = var.project_name
  environment  = var.environment
}

# 5. CLOUDWATCH (log groups)
module "cloudwatch" {
  source = "../../modules/cloudwatch"

  project_name   = var.project_name
  environment    = var.environment
  retention_days = var.log_retention_days
}

# 6. SECRETS MANAGER (value set manually)
module "secrets_manager" {
  source = "../../modules/secrets_manager"

  project_name = var.project_name
  environment  = var.environment
}

# 7. IAM
module "iam" {
  source = "../../modules/iam"

  project_name                = var.project_name
  environment                 = var.environment
  region                      = var.aws_region
  data_bucket_name            = module.s3.data_bucket_name
  artifacts_bucket_arn        = module.s3.artifacts_bucket_arn
  frontend_bucket_arn         = module.s3.frontend_bucket_arn
  cloudfront_distribution_arn = module.cloudfront.distribution_arn
  ecr_repository_arn          = module.ecr.repository_arn
  batch_log_group_arn         = module.cloudwatch.batch_log_group_arn
  ec2_log_group_arns          = module.cloudwatch.ec2_log_group_arns
  codebuild_log_group_arn     = module.cloudwatch.codebuild_log_group_arn
  batch_secret_arn            = module.secrets_manager.secret_arn
  backend_env_secret_arn      = module.secrets_manager.backend_env_secret_arn
}

# 8. EC2 (app host)
module "ec2" {
  source = "../../modules/ec2"

  project_name          = var.project_name
  environment           = var.environment
  key_pair_name         = var.key_pair_name
  key_bucket            = var.state_bucket_name
  ami_id                = var.ami_id
  instance_type         = var.instance_type
  root_volume_size      = var.root_volume_size
  subnet_id             = data.aws_subnets.default.ids[0]
  security_group_id     = module.security_group.ec2_sg_id
  instance_profile_name = module.iam.ec2_instance_profile_name
  user_data = templatefile("${path.module}/../../ec2/user-data.sh", {
    syslog_log_group   = module.cloudwatch.syslog_log_group
    userdata_log_group = module.cloudwatch.userdata_log_group
    backend_log_group  = module.cloudwatch.backend_log_group
  })
  codedeploy_tag_value = local.codedeploy_tag_value
}

# 9. BATCH (conversion jobs)
module "batch" {
  source = "../../modules/batch"

  project_name          = var.project_name
  environment           = var.environment
  region                = var.aws_region
  subnet_ids            = data.aws_subnets.public.ids
  security_group_id     = module.security_group.batch_sg_id
  max_vcpus             = var.batch_max_vcpus
  vcpu                  = var.batch_vcpu
  memory_mib            = var.batch_memory_mib
  image_repository_url  = module.ecr.repository_url
  job_role_arn          = module.iam.batch_job_role_arn
  execution_role_arn    = module.iam.batch_execution_role_arn
  environment_variables = merge(var.batch_environment, {
    DOMAIN    = "https://${module.cloudfront.domain_name}"
    S3_BUCKET = module.s3.data_bucket_name
    S3_REGION = var.aws_region
  })
  secret_arn            = module.secrets_manager.secret_arn
  log_group_name        = module.cloudwatch.batch_log_group_name
}

# 10. PIPELINE (CodeBuild, CodeDeploy, 2 pipelines)
module "pipeline" {
  source = "../../modules/pipeline"

  project_name       = var.project_name
  environment        = var.environment
  region             = var.aws_region
  codestar_connection_arn = var.codestar_connection_arn
  github_owner       = var.github_owner
  frontend_github_repo = var.frontend_github_repo
  backend_github_repo  = var.backend_github_repo
  github_branch      = var.github_branch
  manual_approval    = var.manual_approval
  frontend_run_tests = var.frontend_run_tests
  backend_run_tests  = var.backend_run_tests

  codebuild_role_arn    = module.iam.codebuild_role_arn
  codedeploy_role_arn   = module.iam.codedeploy_role_arn
  codepipeline_role_arn = module.iam.codepipeline_role_arn
  codepipeline_role_id  = module.iam.codepipeline_role_id

  artifacts_bucket_name      = module.s3.artifacts_bucket_name
  artifacts_bucket_arn       = module.s3.artifacts_bucket_arn
  codebuild_log_group_name   = module.cloudwatch.codebuild_log_group_name
  frontend_bucket_name       = module.s3.frontend_bucket_name
  cloudfront_distribution_id = module.cloudfront.distribution_id
  site_url                   = "https://${module.cloudfront.domain_name}"
  conversion_repository_name = module.ecr.repository_name
  conversion_repository_url  = module.ecr.repository_url
  backend_env_secret_name    = module.secrets_manager.backend_env_secret_name
  batch_job_definition_name  = module.batch.job_definition_name
  codedeploy_tag_value       = local.codedeploy_tag_value
}
