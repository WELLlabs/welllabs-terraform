output "instance_id" {
  value = aws_instance.app.id
}

output "public_ip" {
  value = aws_eip.app.public_ip
}

output "public_dns" {
  description = "AWS DNS name of the Elastic IP"
  value       = aws_eip.app.public_dns
}

output "key_pair_name" {
  value = aws_key_pair.ssh.key_name
}

output "private_key_s3_uri" {
  value = "s3://${aws_s3_object.ssh_private_key.bucket}/${aws_s3_object.ssh_private_key.key}"
}

output "private_key_pem" {
  value     = tls_private_key.ssh.private_key_pem
  sensitive = true
}
