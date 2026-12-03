# ============================================
# Secrets Manager Module
# Creates the secret container only; set the JSON value manually, e.g.
#   {"POSTGRES_URL":"...","SECRET":"...","EMAIL_GATEWAY_KEY":"..."}
# ============================================

resource "aws_secretsmanager_secret" "batch_env" {
  name                    = "${var.project_name}-${var.environment}-batch-env"
  description             = "Secret settings for Batch conversion jobs (JSON)"
  recovery_window_in_days = 7

  tags = {
    Name        = "${var.project_name}-${var.environment}-app-config"
    Environment = var.environment
    ManagedBy   = "terraform"
    Note        = "Secret values must be filled manually in AWS Console"
  }
}

# Backend .env on EC2. The CodeDeploy BeforeInstall hook reads it with the
# EC2 role and writes /opt/data-platform/.env on every deploy.
# Value: one JSON object, {"POSTGRES_URL":"...","SECRET":"...","HOST_NAME":"WELL Labs",...}
resource "aws_secretsmanager_secret" "backend_env" {
  name                    = "${var.project_name}-${var.environment}-backend-env"
  description             = "Backend .env for the EC2 host (JSON, set manually)"
  recovery_window_in_days = 7

  tags = {
    Name        = "${var.project_name}-${var.environment}-backend-env"
    Environment = var.environment
    ManagedBy   = "terraform"
    Note        = "Secret values must be filled manually in AWS Console"
  }
}
