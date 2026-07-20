# ============================================
# IAM Module — EC2 Role
# Permissions:  S3 app bucket  |  CloudWatch Agent  |  SSM
# ============================================

# ---- Trust policy: allow EC2 to assume this role ----
data "aws_iam_policy_document" "assume_role" {
  statement {
    sid     = "AllowEC2Assume"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ec2_role" {
  name               = "${var.project_name}-${var.environment}-ec2-role"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-ec2-role"
  })
}

# ============================================================
# Policy 1 — S3 app-data bucket access
# ============================================================
data "aws_iam_policy_document" "s3_access" {
  statement {
    sid    = "AllowAppBucketAccess"
    effect = "Allow"

    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:ListBucket",
    ]

    resources = [
      "arn:aws:s3:::${var.bucket_name}",
      "arn:aws:s3:::${var.bucket_name}/*",
    ]
  }
}

resource "aws_iam_policy" "s3_access" {
  name        = "${var.project_name}-${var.environment}-s3-access"
  description = "Allows EC2 to read/write its application S3 bucket"
  policy      = data.aws_iam_policy_document.s3_access.json

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "s3_access" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = aws_iam_policy.s3_access.arn
}

# ============================================================
# Policy 2 — CloudWatch Agent (logs + custom metrics)
# ============================================================
data "aws_iam_policy_document" "cloudwatch_agent" {
  # Log delivery permissions
  statement {
    sid    = "AllowCWLogs"
    effect = "Allow"

    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]

    resources = ["*"]
  }

  # Custom metrics (cpu_usage_user, mem_used_percent, disk_used_percent, etc.)
  statement {
    sid    = "AllowCWMetrics"
    effect = "Allow"

    actions = [
      "cloudwatch:PutMetricData",
    ]

    resources = ["*"]
  }

  # CW Agent fetches its config from SSM Parameter Store
  statement {
    sid    = "AllowSSMParameterRead"
    effect = "Allow"

    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
    ]

    resources = [
      "arn:aws:ssm:*:*:parameter/AmazonCloudWatch-*",
    ]
  }

  # EC2 describe calls needed by CW Agent
  statement {
    sid    = "AllowEC2Describe"
    effect = "Allow"

    actions = [
      "ec2:DescribeTags",
      "ec2:DescribeInstances",
    ]

    resources = ["*"]
  }
}

resource "aws_iam_policy" "cloudwatch_agent" {
  name        = "${var.project_name}-${var.environment}-cloudwatch-agent"
  description = "Allows CloudWatch Agent to ship logs and custom metrics"
  policy      = data.aws_iam_policy_document.cloudwatch_agent.json

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  role       = aws_iam_role.ec2_role.name
  policy_arn = aws_iam_policy.cloudwatch_agent.arn
}

# ============================================================
# Policy 3 — SSM Session Manager (connect without SSH)
# ============================================================
resource "aws_iam_role_policy_attachment" "ssm" {
  count      = var.enable_ssm ? 1 : 0
  role       = aws_iam_role.ec2_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# ============================================================
# Instance Profile
# ============================================================
resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.project_name}-${var.environment}-ec2-profile"
  role = aws_iam_role.ec2_role.name

  tags = merge(var.tags, {
    Name = "${var.project_name}-${var.environment}-ec2-profile"
  })
}
