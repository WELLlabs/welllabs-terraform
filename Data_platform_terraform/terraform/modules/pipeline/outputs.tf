output "frontend_pipeline_name" {
  value = aws_codepipeline.frontend.name
}

output "backend_pipeline_name" {
  value = aws_codepipeline.backend.name
}

output "codedeploy_app_name" {
  value = aws_codedeploy_app.backend.name
}
