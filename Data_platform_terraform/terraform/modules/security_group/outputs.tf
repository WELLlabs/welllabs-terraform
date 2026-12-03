output "ec2_sg_id" {
  value = aws_security_group.ec2.id
}

output "batch_sg_id" {
  value = aws_security_group.batch.id
}
