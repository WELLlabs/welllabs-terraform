# ============================================================
# outputs.tf
# ============================================================

output "elastic_ip" {
  description = "Elastic IP address (point auth.welllabs.org DNS A-record to this)"
  value       = module.ec2.elastic_ip
}

output "instance_id" {
  description = "EC2 Instance ID"
  value       = module.ec2.instance_id
}

output "private_ip" {
  description = "EC2 private IP"
  value       = module.ec2.private_ip
}

output "ec2_security_group_id" {
  description = "Authentik EC2 SG ID — add it MANUALLY as 5432 source on the existing RDS SG"
  value       = module.security_group.sg_id
}

output "cloudwatch_log_groups" {
  description = "CloudWatch log groups (syslog, userdata, nginx)"
  value       = module.cloudwatch.log_groups
}

output "ssm_connect" {
  description = "Connect to EC2 via SSM Session Manager (no SSH port needed)"
  value       = "aws ssm start-session --target ${module.ec2.instance_id} --region ${var.aws_region}"
}

output "ssh_connect" {
  description = "SSH command (only when my_ip is set)"
  value       = var.my_ip != "" ? "ssh -i ~/.ssh/${var.key_pair_name}.pem ubuntu@${module.ec2.elastic_ip}" : "SSH disabled (my_ip empty) - use ssm_connect"
}

output "private_key_s3_uri" {
  description = "S3 location of the private key copy"
  value       = module.ec2.private_key_s3_uri
}

output "private_key_pem" {
  description = "Private SSH key (sensitive)"
  value       = module.ec2.private_key_pem
  sensitive   = true
}

output "vpc_id" {
  description = "VPC used for the EC2 (must be the same VPC as the RDS)"
  value       = data.aws_vpc.selected.id
}
