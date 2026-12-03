output "ec2_instance_profile_name" {
  description = "IAM Instance Profile name to attach to EC2"
  value       = aws_iam_instance_profile.ec2_profile.name
}
