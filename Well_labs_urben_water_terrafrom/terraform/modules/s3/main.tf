resource "aws_s3_bucket" "well_labs_bucket" {
  bucket        = "${var.project_name}-${var.environment}-bucket"
  force_destroy = true

  tags = {
    Name = "${var.project_name}-${var.environment}-bucket"
  }
}

resource "aws_s3_bucket_versioning" "app_versioning" {
  bucket = aws_s3_bucket.well_labs_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "app_sse" {
  bucket = aws_s3_bucket.well_labs_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "app_public_block" {
  bucket = aws_s3_bucket.well_labs_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_cors_configuration" "app_cors" {
  bucket = aws_s3_bucket.well_labs_bucket.id

  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["GET", "PUT", "POST", "DELETE", "HEAD"]
    allowed_origins = ["*"]   # Tighten to your domain in production
    expose_headers  = ["ETag"]
    max_age_seconds = 3000
  }
}
