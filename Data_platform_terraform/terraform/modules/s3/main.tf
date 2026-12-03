# ============================================
# S3 Module - frontend + pipeline artifacts + app data (new, unless an existing one is given)
# ============================================

# Bucket names are global across all AWS accounts; <project>-<env>-<purpose> must be unused.
locals {
  create_data      = var.data_bucket_name == null
  data_bucket_name = local.create_data ? "${var.project_name}-${var.environment}-data" : var.data_bucket_name

  buckets = merge(
    {
      frontend  = "${var.project_name}-${var.environment}-frontend"
      artifacts = "${var.project_name}-${var.environment}-artifacts"
    },
    local.create_data ? { data = local.data_bucket_name } : {}
  )
}

resource "aws_s3_bucket" "this" {
  for_each = local.buckets

  bucket = each.value
  tags   = { Name = each.value }
}

resource "aws_s3_bucket_public_access_block" "this" {
  for_each = local.buckets

  bucket                  = aws_s3_bucket.this[each.key].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  for_each = local.buckets

  bucket = aws_s3_bucket.this[each.key].id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}


# Artifacts: only needed between pipeline stages.
resource "aws_s3_bucket_lifecycle_configuration" "artifacts" {
  bucket = aws_s3_bucket.this["artifacts"].id

  rule {
    id     = "expire-artifacts"
    status = "Enabled"
    filter {}
    expiration {
      days = var.artifact_retention_days
    }
  }
}

# Data bucket (only when created here): the browser uploads file parts
# directly with presigned URLs and reads the ETag of each part.
resource "aws_s3_bucket_cors_configuration" "data" {
  count  = local.create_data ? 1 : 0
  bucket = aws_s3_bucket.this["data"].id

  cors_rule {
    allowed_methods = ["PUT", "GET", "HEAD"]
    allowed_origins = var.data_cors_allowed_origins
    allowed_headers = ["*"]
    expose_headers  = ["ETag"]
    max_age_seconds = 3000
  }
}
