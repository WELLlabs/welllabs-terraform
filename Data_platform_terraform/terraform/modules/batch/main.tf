# ============================================
# Batch Module - file conversion jobs (Fargate)
# ============================================

locals {
  name = "${var.project_name}-${var.environment}-conversion"
}

resource "aws_batch_compute_environment" "this" {
  compute_environment_name = local.name
  type                     = "MANAGED"

  compute_resources {
    type               = "FARGATE"
    max_vcpus          = var.max_vcpus
    subnets            = var.subnet_ids
    security_group_ids = [var.security_group_id]
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_batch_job_queue" "this" {
  name     = local.name
  state    = "ENABLED"
  priority = 1

  compute_environment_order {
    order               = 1
    compute_environment = aws_batch_compute_environment.this.arn
  }
}

resource "aws_batch_job_definition" "this" {
  name                  = local.name
  type                  = "container"
  platform_capabilities = ["FARGATE"]
  parameters            = { cloud_file_id = "none" }

  container_properties = jsonencode({
    # First revision only; the UpdateBatch pipeline stage registers new
    # revisions with each commit's image (see lifecycle below).
    image            = "${var.image_repository_url}:initial"
    command          = ["uv", "run", "python", "batch_convert.py", "Ref::cloud_file_id"]
    jobRoleArn       = var.job_role_arn
    executionRoleArn = var.execution_role_arn

    resourceRequirements = [
      { type = "VCPU", value = tostring(var.vcpu) },
      { type = "MEMORY", value = tostring(var.memory_mib) },
    ]
    ephemeralStorage = { sizeInGiB = 50 }

    # Default VPC subnets have no NAT: a public IP is needed to reach ECR.
    networkConfiguration = { assignPublicIp = "ENABLED" }

    environment = [for k, v in var.environment_variables : { name = k, value = v }]
    secrets = [for k in var.secret_keys : {
      name      = k
      valueFrom = "${var.secret_arn}:${k}::"
    }]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = var.log_group_name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "conversion"
      }
    }
  })

  timeout {
    attempt_duration_seconds = 2400 # Celery task allowed 2100 s
  }

  # Retry only infrastructure failures, never conversion errors.
  retry_strategy {
    attempts = 2
    evaluate_on_exit {
      action           = "RETRY"
      on_status_reason = "Task failed to start*"
    }
    evaluate_on_exit {
      action    = "EXIT"
      on_reason = "*"
    }
  }

  # The pipeline owns the image; Terraform must not roll it back.
  lifecycle {
    ignore_changes = [container_properties]
  }
}
