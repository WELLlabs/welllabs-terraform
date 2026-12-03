# ============================================
# Pipeline Module
#   Frontend: Source -> Build -> [Approval] -> Deploy (S3 + CloudFront invalidation)
#   Backend : Source -> Build -> [Approval] -> Deploy (CodeDeploy on EC2) -> UpdateBatch
# Buildspecs are read from the app repo (deployment/buildspecs/).
# ============================================

locals {
  name = "${var.project_name}-${var.environment}"

  codebuild_projects = {
    frontend-build = {
      buildspec  = "deployment/buildspecs/frontend-build.yml"
      privileged = false
      timeout    = 30
      env        = { RUN_TESTS = tostring(var.frontend_run_tests) }
    }
    frontend-deploy = {
      buildspec  = "deployment/buildspecs/frontend-deploy.yml"
      privileged = false
      timeout    = 30
      env = {
        FRONTEND_BUCKET = var.frontend_bucket_name
        DISTRIBUTION_ID = var.cloudfront_distribution_id
        SITE_URL        = var.site_url
      }
    }
    backend-build = {
      buildspec  = "deployment/buildspecs/backend-build.yml"
      privileged = true # docker build (conversion image)
      timeout    = 60
      env = {
        RUN_TESTS             = tostring(var.backend_run_tests)
        ECR_REGISTRY          = split("/", var.conversion_repository_url)[0]
        CONVERSION_REPO       = var.conversion_repository_name
        CONVERSION_DOCKERFILE = "src/api/Dockerfile.conversion"
        BACKEND_DOCKERFILE    = "src/api/Dockerfile.api"   # must match deployment/ec2/docker-compose.yml
        EMAIL_DOCKERFILE      = "src/api/Dockerfile.email" # must match deployment/ec2/docker-compose.yml
        COMPOSE_PROJECT       = var.project_name
        PROXY_PORT            = "80" # must match security_group origin_port and cloudfront backend_origin_port
        BACKEND_ENV_SECRET_ID = var.backend_env_secret_name # name only, written to deploy.env
      }
    }
    batch-update = {
      buildspec  = "deployment/buildspecs/batch-update.yml"
      privileged = false
      timeout    = 15
      env = {
        JOB_DEFINITION_NAME   = var.batch_job_definition_name
        CONVERSION_IMAGE_REPO = var.conversion_repository_url
      }
    }
  }
}

# ---- 1. CODEBUILD PROJECTS ----
resource "aws_codebuild_project" "this" {
  for_each = local.codebuild_projects

  name          = "${local.name}-${each.key}"
  service_role  = var.codebuild_role_arn
  build_timeout = each.value.timeout

  source {
    type      = "CODEPIPELINE"
    buildspec = each.value.buildspec
  }

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type    = "BUILD_GENERAL1_MEDIUM"
    image           = "aws/codebuild/amazonlinux-x86_64-standard:5.0"
    type            = "LINUX_CONTAINER"
    privileged_mode = each.value.privileged

    dynamic "environment_variable" {
      for_each = each.value.env
      content {
        name  = environment_variable.key
        value = environment_variable.value
      }
    }
  }

  logs_config {
    cloudwatch_logs {
      group_name  = var.codebuild_log_group_name
      stream_name = each.key
    }
  }
}

# ---- 2. CODEDEPLOY (backend on EC2, automatic rollback) ----
resource "aws_codedeploy_app" "backend" {
  name             = "${local.name}-backend"
  compute_platform = "Server"
}

resource "aws_codedeploy_deployment_group" "backend" {
  app_name               = aws_codedeploy_app.backend.name
  deployment_group_name  = "${local.name}-backend"
  service_role_arn       = var.codedeploy_role_arn
  deployment_config_name = "CodeDeployDefault.OneAtATime"

  ec2_tag_set {
    ec2_tag_filter {
      type  = "KEY_AND_VALUE"
      key   = "CodeDeployTarget"
      value = var.codedeploy_tag_value
    }
  }

  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE"]
  }
}

# ---- 3. FRONTEND PIPELINE ----
resource "aws_codepipeline" "frontend" {
  name     = "${local.name}-frontend"
  role_arn = var.codepipeline_role_arn

  artifact_store {
    location = var.artifacts_bucket_name
    type     = "S3"
  }

  stage {
    name = "Source"
    action {
      name             = "Source"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeStarSourceConnection"
      version          = "1"
      output_artifacts = ["source_output"]
      configuration = {
        ConnectionArn    = var.codestar_connection_arn
        FullRepositoryId = "${var.github_owner}/${var.frontend_github_repo}"
        BranchName       = var.github_branch
      }
    }
  }

  stage {
    name = "Build"
    action {
      name             = "Build"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      version          = "1"
      input_artifacts  = ["source_output"]
      output_artifacts = ["build_output"]
      configuration    = { ProjectName = aws_codebuild_project.this["frontend-build"].name }
    }
  }

  dynamic "stage" {
    for_each = var.manual_approval ? [1] : []
    content {
      name = "Approval"
      action {
        name     = "Approval"
        category = "Approval"
        owner    = "AWS"
        provider = "Manual"
        version  = "1"
      }
    }
  }

  stage {
    name = "Deploy"
    action {
      name            = "Deploy"
      category        = "Build"
      owner           = "AWS"
      provider        = "CodeBuild"
      version         = "1"
      input_artifacts = ["source_output", "build_output"]
      configuration = {
        ProjectName   = aws_codebuild_project.this["frontend-deploy"].name
        PrimarySource = "source_output"
      }
    }
  }
}

# ---- 4. BACKEND PIPELINE ----
resource "aws_codepipeline" "backend" {
  name     = "${local.name}-backend"
  role_arn = var.codepipeline_role_arn

  artifact_store {
    location = var.artifacts_bucket_name
    type     = "S3"
  }

  stage {
    name = "Source"
    action {
      name             = "Source"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeStarSourceConnection"
      version          = "1"
      output_artifacts = ["source_output"]
      configuration = {
        ConnectionArn    = var.codestar_connection_arn
        FullRepositoryId = "${var.github_owner}/${var.backend_github_repo}"
        BranchName       = var.github_branch
      }
    }
  }

  stage {
    name = "Build"
    action {
      name             = "Build"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      version          = "1"
      input_artifacts  = ["source_output"]
      output_artifacts = ["build_output"]
      configuration    = { ProjectName = aws_codebuild_project.this["backend-build"].name }
    }
  }

  dynamic "stage" {
    for_each = var.manual_approval ? [1] : []
    content {
      name = "Approval"
      action {
        name     = "Approval"
        category = "Approval"
        owner    = "AWS"
        provider = "Manual"
        version  = "1"
      }
    }
  }

  stage {
    name = "Deploy"
    action {
      name            = "Deploy"
      category        = "Deploy"
      owner           = "AWS"
      provider        = "CodeDeploy"
      version         = "1"
      input_artifacts = ["build_output"]
      configuration = {
        ApplicationName     = aws_codedeploy_app.backend.name
        DeploymentGroupName = aws_codedeploy_deployment_group.backend.deployment_group_name
      }
    }
  }

  # Runs only after the EC2 deploy succeeded (new DB schema in place).
  stage {
    name = "UpdateBatch"
    action {
      name            = "UpdateBatch"
      category        = "Build"
      owner           = "AWS"
      provider        = "CodeBuild"
      version         = "1"
      input_artifacts = ["build_output"]
      configuration   = { ProjectName = aws_codebuild_project.this["batch-update"].name }
    }
  }
}

# ---- 5. CODEPIPELINE ROLE POLICY (needs the resources above) ----
resource "aws_iam_role_policy" "codepipeline" {
  name = "${local.name}-codepipeline-policy"
  role = var.codepipeline_role_id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "Artifacts"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject"]
        Resource = "${var.artifacts_bucket_arn}/*"
      },
      {
        Sid      = "ArtifactsBucket"
        Effect   = "Allow"
        Action   = ["s3:GetBucketVersioning", "s3:GetBucketLocation", "s3:ListBucket"]
        Resource = var.artifacts_bucket_arn
      },
      {
        Sid      = "GitHub"
        Effect   = "Allow"
        Action   = ["codestar-connections:UseConnection", "codeconnections:UseConnection"]
        Resource = var.codestar_connection_arn
      },
      {
        Sid      = "CodeBuild"
        Effect   = "Allow"
        Action   = ["codebuild:StartBuild", "codebuild:BatchGetBuilds"]
        Resource = [for p in aws_codebuild_project.this : p.arn]
      },
      {
        Sid    = "CodeDeploy"
        Effect = "Allow"
        Action = [
          "codedeploy:CreateDeployment", "codedeploy:GetDeployment", "codedeploy:GetApplication",
          "codedeploy:GetApplicationRevision", "codedeploy:RegisterApplicationRevision", "codedeploy:GetDeploymentConfig",
        ]
        Resource = [
          aws_codedeploy_app.backend.arn,
          aws_codedeploy_deployment_group.backend.arn,
          "arn:aws:codedeploy:${var.region}:${data.aws_caller_identity.current.account_id}:deploymentconfig:*",
        ]
      },
    ]
  })
}

data "aws_caller_identity" "current" {}
