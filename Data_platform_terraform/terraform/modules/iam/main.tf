# ============================================
# IAM Module
#   1. EC2 instance role      4. CodeBuild role (all 4 build projects)
#   2. Batch job role         5. CodeDeploy role
#   3. Batch execution role   6. CodePipeline role (policy in pipeline module)
# ============================================

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  name   = "${var.project_name}-${var.environment}"
  arn    = "arn:${data.aws_partition.current.partition}"
  prefix = "${var.region}:${data.aws_caller_identity.current.account_id}"

  data_bucket_arn = "${local.arn}:s3:::${var.data_bucket_name}"

  # Built from names, so IAM does not depend on the resources that use it.
  batch_job_queue_arn = "${local.arn}:batch:${local.prefix}:job-queue/${local.name}-conversion"
  batch_job_def_arn   = "${local.arn}:batch:${local.prefix}:job-definition/${local.name}-conversion*"
  codedeploy_group    = "${local.arn}:codedeploy:${local.prefix}:deploymentgroup:${local.name}-backend/${local.name}-backend"
}

# ---- 1. EC2 INSTANCE ROLE ----
resource "aws_iam_role" "ec2" {
  name = "${local.name}-ec2-role"

  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "ec2.amazonaws.com" } }]
  })
}

resource "aws_iam_instance_profile" "ec2" {
  name = "${local.name}-ec2-profile"
  role = aws_iam_role.ec2.name
}

resource "aws_iam_role_policy" "ec2" {
  name = "${local.name}-ec2-policy"
  role = aws_iam_role.ec2.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "DataBucketObjects"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts"]
        Resource = "${local.data_bucket_arn}/*"
      },
      {
        Sid      = "DataBucketList"
        Effect   = "Allow"
        Action   = ["s3:ListBucket", "s3:ListBucketMultipartUploads"]
        Resource = local.data_bucket_arn
      },
      {
        Sid      = "CodeDeployRevisions" # agent downloads the revision
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:GetObjectVersion"]
        Resource = "${var.artifacts_bucket_arn}/*"
      },
      {
        Sid    = "CodeDeployAgent" # these actions have no resource-level permissions
        Effect = "Allow"
        Action = [
          "codedeploy-commands-secure:GetDeploymentSpecification",
          "codedeploy-commands-secure:PollHostCommand",
          "codedeploy-commands-secure:PutHostCommandAcknowledgement",
          "codedeploy-commands-secure:PutHostCommandComplete",
        ]
        Resource = "*"
      },
      {
        Sid      = "DetectRollback" # hooks skip migrations on a rollback
        Effect   = "Allow"
        Action   = ["codedeploy:GetDeployment"]
        Resource = local.codedeploy_group
      },
      {
        Sid      = "SubmitConversionJobs"
        Effect   = "Allow"
        Action   = ["batch:SubmitJob"]
        Resource = [local.batch_job_queue_arn, local.batch_job_def_arn]
      },
      {
        Sid      = "ReadBackendEnv" # BeforeInstall hook writes .env from this secret only
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = var.backend_env_secret_arn
      },
      {
        Sid      = "CloudWatchAgentLogs" # syslog, userdata, backend log groups only
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents", "logs:DescribeLogStreams"]
        Resource = [for a in var.ec2_log_group_arns : "${a}:*"]
      },
      {
        Sid       = "CloudWatchAgentMetrics" # no resource-level permissions; limited to the agent namespace
        Effect    = "Allow"
        Action    = ["cloudwatch:PutMetricData"]
        Resource  = "*"
        Condition = { StringEquals = { "cloudwatch:namespace" = "CWAgent" } }
      },
      {
        Sid      = "CloudWatchAgentDescribe" # no resource-level permissions
        Effect   = "Allow"
        Action   = ["ec2:DescribeTags"]
        Resource = "*"
      },
    ]
  })
}

# ---- 2. BATCH JOB ROLE (the conversion code) ----
resource "aws_iam_role" "batch_job" {
  name = "${local.name}-batch-job-role"

  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "ecs-tasks.amazonaws.com" } }]
  })
}

resource "aws_iam_role_policy" "batch_job" {
  name = "${local.name}-batch-job-policy"
  role = aws_iam_role.batch_job.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "DataBucketObjects"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = "${local.data_bucket_arn}/*"
      },
      {
        Sid      = "DataBucketList"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = local.data_bucket_arn
      },
    ]
  })
}

# ---- 3. BATCH EXECUTION ROLE (pull image, read secret, write logs) ----
resource "aws_iam_role" "batch_execution" {
  name = "${local.name}-batch-execution-role"

  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "ecs-tasks.amazonaws.com" } }]
  })
}

resource "aws_iam_role_policy" "batch_execution" {
  name = "${local.name}-batch-execution-policy"
  role = aws_iam_role.batch_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "EcrAuth" # no resource-level permissions
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid      = "EcrPull"
        Effect   = "Allow"
        Action   = ["ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:BatchCheckLayerAvailability"]
        Resource = var.ecr_repository_arn
      },
      {
        Sid      = "Logs"
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${var.batch_log_group_arn}:*"
      },
      {
        Sid      = "JobSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = var.batch_secret_arn
      },
    ]
  })
}

# ---- 4. CODEBUILD ROLE (frontend-build, frontend-deploy, backend-build, batch-update) ----
resource "aws_iam_role" "codebuild" {
  name = "${local.name}-codebuild-role"

  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "codebuild.amazonaws.com" } }]
  })
}

resource "aws_iam_role_policy" "codebuild" {
  name = "${local.name}-codebuild-policy"
  role = aws_iam_role.codebuild.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "Logs"
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${var.codebuild_log_group_arn}:*"
      },
      {
        Sid      = "PipelineArtifacts"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject"]
        Resource = "${var.artifacts_bucket_arn}/*"
      },
      {
        Sid      = "PipelineArtifactsBucket"
        Effect   = "Allow"
        Action   = ["s3:GetBucketAcl", "s3:GetBucketLocation"]
        Resource = var.artifacts_bucket_arn
      },
      {
        Sid      = "FrontendUpload" # frontend-deploy
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = "${var.frontend_bucket_arn}/*"
      },
      {
        Sid      = "FrontendList"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = var.frontend_bucket_arn
      },
      {
        Sid      = "CloudFrontInvalidation"
        Effect   = "Allow"
        Action   = ["cloudfront:CreateInvalidation", "cloudfront:GetInvalidation"]
        Resource = var.cloudfront_distribution_arn
      },
      {
        Sid      = "EcrAuth" # no resource-level permissions
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid    = "EcrPushConversion" # backend-build, batch-update
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer", "ecr:DescribeImages",
        ]
        Resource = var.ecr_repository_arn
      },
      {
        Sid      = "BatchDescribe" # no resource-level permissions
        Effect   = "Allow"
        Action   = ["batch:DescribeJobDefinitions"]
        Resource = "*"
      },
      {
        Sid      = "BatchRegister" # batch-update
        Effect   = "Allow"
        Action   = ["batch:RegisterJobDefinition", "batch:TagResource"]
        Resource = local.batch_job_def_arn
      },
      {
        Sid      = "PassBatchRoles"
        Effect   = "Allow"
        Action   = ["iam:PassRole"]
        Resource = [aws_iam_role.batch_job.arn, aws_iam_role.batch_execution.arn]
      },
    ]
  })
}

# ---- 5. CODEDEPLOY ROLE ----
resource "aws_iam_role" "codedeploy" {
  name = "${local.name}-codedeploy-role"

  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "codedeploy.amazonaws.com" } }]
  })
}

resource "aws_iam_role_policy_attachment" "codedeploy" {
  role       = aws_iam_role.codedeploy.name
  policy_arn = "${local.arn}:iam::aws:policy/service-role/AWSCodeDeployRole"
}

# ---- 6. CODEPIPELINE ROLE (policy is added in the pipeline module) ----
resource "aws_iam_role" "codepipeline" {
  name = "${local.name}-codepipeline-role"

  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Action = "sts:AssumeRole", Principal = { Service = "codepipeline.amazonaws.com" } }]
  })
}
