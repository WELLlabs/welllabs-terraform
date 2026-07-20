# ============================================
# Outputs — No-Pipeline Deployment
# ============================================

# ---- EC2 ----
output "instance_id" {
  description = "EC2 instance ID"
  value       = module.ec2.instance_id
}

output "public_ip" {
  description = "Static Elastic IP address of the EC2 instance"
  value       = module.ec2.public_ip
}

output "elastic_ip" {
  description = "Elastic IP address (static — survives instance reboots)"
  value       = module.ec2.elastic_ip
}

output "eip_allocation_id" {
  description = "Elastic IP allocation ID"
  value       = module.ec2.eip_allocation_id
}

output "ssh_command" {
  description = "Ready-to-use SSH command"
  value       = "ssh -i ${var.key_pair_name}.pem ubuntu@${module.ec2.public_ip}"
}

output "private_key_pem" {
  description = "SSH private key — save with: terraform output -raw private_key_pem > key.pem && chmod 400 key.pem"
  value       = module.ec2.private_key_pem
  sensitive   = true
}

output "ssh_key_s3_path" {
  description = "S3 path in state bucket where the SSH private key PEM is stored"
  value       = "s3://${var.project_name}-terraform-state/keys/${var.key_pair_name}.pem"
}

# ---- S3 ----
output "app_bucket" {
  description = "Name of the application S3 bucket"
  value       = module.s3.well_labs_bucket_name
}

output "app_bucket_arn" {
  description = "ARN of the application S3 bucket"
  value       = module.s3.bucket_arn
}

# ---- IAM ----
output "ec2_iam_role_arn" {
  description = "ARN of the EC2 IAM role"
  value       = module.iam.role_arn
}

output "ec2_instance_profile" {
  description = "EC2 instance profile name"
  value       = module.iam.instance_profile_name
}

# ---- CloudWatch ----
output "cw_log_group_userdata" {
  description = "CloudWatch log group for user-data bootstrap logs"
  value       = module.cloudwatch.log_group_userdata
}

output "cw_log_group_syslog" {
  description = "CloudWatch log group for system syslog"
  value       = module.cloudwatch.log_group_syslog
}

output "cw_log_group_backend" {
  description = "CloudWatch log group for backend application logs"
  value       = module.cloudwatch.log_group_backend
}

output "cw_log_group_frontend" {
  description = "CloudWatch log group for frontend logs"
  value       = module.cloudwatch.log_group_frontend
}

# ---- App URLs ----
output "backend_url" {
  description = "Backend URL"
  value       = "http://${module.ec2.public_ip}:${var.backend_port}"
}

output "frontend_url" {
  description = "Frontend URL"
  value       = "http://${module.ec2.public_ip}:${var.frontend_port}"
}
