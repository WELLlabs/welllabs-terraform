# ============================================================
# Root main.tf — Authentik SSO on EC2
# Modules: security_group | iam | cloudwatch | ec2
# RDS is NOT managed or referenced here.
# ============================================================

# VPC: var.vpc_id if set, otherwise the default VPC (must match the RDS VPC)
data "aws_vpc" "selected" {
  id      = var.vpc_id != "" ? var.vpc_id : null
  default = var.vpc_id == "" ? true : null
}

# Default (public) subnets — used only when subnet_id is not set
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.selected.id]
  }

  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

locals {
  subnet_id = var.subnet_id != "" ? var.subnet_id : sort(data.aws_subnets.default.ids)[0] # stable choice
}

# EC2 SG: 80/443 public, SSH only if my_ip is set
module "security_group" {
  source = "./modules/security_group"

  project_name = var.project_name
  environment  = var.environment
  vpc_id       = data.aws_vpc.selected.id
  my_ip        = var.my_ip
}

# EC2 role: SSM + CloudWatch Agent
module "iam" {
  source = "./modules/iam"

  project_name = var.project_name
  environment  = var.environment
}

# EC2 t3.micro, 30 GB gp3 encrypted, Elastic IP, userdata bootstrap
module "ec2" {
  source = "./modules/ec2"

  project_name          = var.project_name
  environment           = var.environment
  instance_type         = var.instance_type
  key_pair_name         = var.key_pair_name
  key_bucket            = var.key_bucket
  subnet_id             = local.subnet_id
  security_group_id     = module.security_group.sg_id
  instance_profile_name = module.iam.ec2_instance_profile_name
  ami_id                = var.ami_id
  log_groups            = module.cloudwatch.log_groups # log groups created before EC2
}

# Log groups (syslog, userdata, nginx) — no alarms
module "cloudwatch" {
  source = "./modules/cloudwatch"

  project_name = var.project_name
  environment  = var.environment
}
