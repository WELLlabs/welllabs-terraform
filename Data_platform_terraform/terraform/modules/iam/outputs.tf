output "ec2_instance_profile_name" {
  value = aws_iam_instance_profile.ec2.name
}

output "batch_job_role_arn" {
  value = aws_iam_role.batch_job.arn
}

output "batch_execution_role_arn" {
  value = aws_iam_role.batch_execution.arn
}

output "codebuild_role_arn" {
  value = aws_iam_role.codebuild.arn
}

output "codedeploy_role_arn" {
  value = aws_iam_role.codedeploy.arn
}

output "codepipeline_role_arn" {
  value = aws_iam_role.codepipeline.arn
}

output "codepipeline_role_id" {
  value = aws_iam_role.codepipeline.id
}
