# ============================================
# EC2 Module - Outputs
# ============================================

output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.app_server.id
}

output "private_ip" {
  description = "Private IP of the EC2 instance"
  value       = aws_instance.app_server.private_ip
}

output "elastic_ip" {
  description = "Elastic IP address of the EC2 instance"
  value       = aws_eip.app_eip.public_ip
}

output "private_key_s3_uri" {
  description = "S3 location of the private key copy"
  value       = "s3://${aws_s3_object.ssh_private_key.bucket}/${aws_s3_object.ssh_private_key.key}"
}

output "private_key_pem" {
  description = "Private SSH key (save this to a .pem file for SSH access)"
  value       = tls_private_key.ssh_key.private_key_pem
  sensitive   = true
}
