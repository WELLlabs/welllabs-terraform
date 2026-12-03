# ============================================
# ECR Module - conversion image (used by AWS Batch)
# ============================================

resource "aws_ecr_repository" "conversion" {
  name                 = "${var.project_name}-${var.environment}-conversion"
  image_tag_mutability = "IMMUTABLE" # one tag per commit

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = { Name = "${var.project_name}-${var.environment}-conversion" }
}

resource "aws_ecr_lifecycle_policy" "conversion" {
  repository = aws_ecr_repository.conversion.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the 20 most recent images"
      selection    = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = 20 }
      action       = { type = "expire" }
    }]
  })
}
