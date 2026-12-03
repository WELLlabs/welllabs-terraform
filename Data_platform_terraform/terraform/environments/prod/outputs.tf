# ============================================
# Outputs
# ============================================

output "site_url" {
  description = "Site URL; also the DOMAIN value in the host .env"
  value       = "https://${module.cloudfront.domain_name}"
}

output "cloudfront_distribution_id" {
  value = module.cloudfront.distribution_id
}

output "data_bucket_name" {
  description = "S3_BUCKET in the host .env"
  value       = module.s3.data_bucket_name
}

output "frontend_bucket_name" {
  value = module.s3.frontend_bucket_name
}

output "ec2_instance_id" {
  value = module.ec2.instance_id
}

output "key_pair_name" {
  value = module.ec2.key_pair_name
}

output "private_key_pem" {
  description = "SSH private key; deploy.sh saves it to ~/.ssh/<key_pair_name>.pem"
  value       = module.ec2.private_key_pem
  sensitive   = true
}

output "private_key_s3_uri" {
  description = "Copy of the SSH private key in the state bucket"
  value       = module.ec2.private_key_s3_uri
}

output "ssh_connect" {
  value = "ssh -i ~/.ssh/${module.ec2.key_pair_name}.pem ubuntu@${module.ec2.public_ip}"
}

output "ec2_public_ip" {
  description = "Point the backend_origin_domain A record here"
  value       = module.ec2.public_ip
}

output "conversion_repository_url" {
  value = module.ecr.repository_url
}

output "batch_job_queue" {
  description = "BATCH_JOB_QUEUE in the host .env"
  value       = module.batch.job_queue_name
}

output "batch_job_definition" {
  description = "BATCH_JOB_DEFINITION in the host .env"
  value       = module.batch.job_definition_name
}

output "batch_env_secret_arn" {
  description = "Set its JSON value manually before conversion jobs run"
  value       = module.secrets_manager.secret_arn
}

output "backend_env_secret_name" {
  description = "Set its JSON value manually before the first backend deploy (becomes /opt/data-platform/.env)"
  value       = module.secrets_manager.backend_env_secret_name
}

output "pipelines" {
  value = [module.pipeline.frontend_pipeline_name, module.pipeline.backend_pipeline_name]
}
