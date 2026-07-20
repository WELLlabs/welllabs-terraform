output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.app_server.id
}

output "public_ip" {
  description = "Elastic (static) public IP address"
  value       = aws_eip.app_eip.public_ip
}

output "elastic_ip" {
  description = "Elastic IP address (same as public_ip, explicit alias)"
  value       = aws_eip.app_eip.public_ip
}

output "eip_allocation_id" {
  description = "Allocation ID of the Elastic IP"
  value       = aws_eip.app_eip.allocation_id
}

output "private_key_pem" {
  description = "RSA private key in PEM format — keep this secret"
  value       = tls_private_key.ssh_key.private_key_pem
  sensitive   = true
}
