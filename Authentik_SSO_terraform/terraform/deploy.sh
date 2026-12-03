#!/bin/bash

# ==============================================================================
# WELL LABS – Terraform Deployment Script (Authentik SSO)
# USAGE:
#   ./deploy.sh [dev|prod]          → Init + Plan + Confirm + Apply
#   ./deploy.sh [dev|prod] destroy  → Destroy resources for the environment
# ==============================================================================

set -e

# ============================================
# VALIDATE ARGUMENTS
# ============================================
ENVIRONMENT=$1
ACTION=$2

if [ -z "$ENVIRONMENT" ] || { [ "$ENVIRONMENT" != "dev" ] && [ "$ENVIRONMENT" != "prod" ]; }; then
    echo "=========================================="
    echo "  WELL LABS — Terraform Deployment Script"
    echo "=========================================="
    echo ""
    echo "  Usage:"
    echo "    ./deploy.sh [dev|prod]             Deploy environment"
    echo "    ./deploy.sh [dev|prod] destroy     Destroy environment"
    echo ""
    echo "  Examples:"
    echo "    ./deploy.sh dev                    Deploy dev environment"
    echo "    ./deploy.sh prod                   Deploy prod environment"
    echo "    ./deploy.sh prod destroy           Destroy prod environment"
    echo ""
    exit 1
fi

if [ -n "$ACTION" ] && [ "$ACTION" != "destroy" ]; then
    echo "Error: Invalid action '$ACTION'. Use 'destroy' or leave empty."
    exit 1
fi

ENV_FILE="environments/${ENVIRONMENT}/terraform.tfvars"

if [ ! -f "$ENV_FILE" ]; then
    echo "Error: Environment variables file '$ENV_FILE' not found!"
    exit 1
fi

# ============================================
# VARIABLES
# ============================================
PROJECT_NAME=$(grep -E '^\s*project_name\s*=' "$ENV_FILE" | cut -d '"' -f 2)
AWS_REGION=$(grep -E '^\s*aws_region\s*=' "$ENV_FILE" | cut -d '"' -f 2)
KEY_PAIR_NAME=$(grep -E '^\s*key_pair_name\s*=' "$ENV_FILE" | cut -d '"' -f 2)

# Read state bucket from backend.tf
STATE_BUCKET=$(grep -E '^\s*bucket\s*=' backend.tf | cut -d '"' -f 2)
if [ -z "$STATE_BUCKET" ]; then
    STATE_BUCKET="${PROJECT_NAME}-terraform-state"
fi
STATE_REGION="${AWS_REGION:-ap-south-1}"
# Separate state per environment so dev and prod never overwrite each other
STATE_KEY="authentik/${ENVIRONMENT}/terraform.tfstate"

# ============================================
# CREATE S3 STATE BUCKET (if not exists)
# ============================================
echo ""
echo "------------------------------------------"
echo "  Checking S3 state bucket ($STATE_BUCKET)..."
echo "------------------------------------------"
echo ""

if aws s3api head-bucket --bucket "$STATE_BUCKET" --region "$STATE_REGION" 2>/dev/null; then
    echo "✓ Bucket '$STATE_BUCKET' already exists. Using it."
else
    echo "→ Bucket '$STATE_BUCKET' does not exist. Creating..."
    if [ "$STATE_REGION" = "us-east-1" ]; then
        aws s3api create-bucket --bucket "$STATE_BUCKET" --region "$STATE_REGION"
    else
        aws s3api create-bucket \
            --bucket "$STATE_BUCKET" \
            --region "$STATE_REGION" \
            --create-bucket-configuration LocationConstraint="$STATE_REGION"
    fi
    echo "✓ Bucket '$STATE_BUCKET' created successfully."
fi
# Versioning allows recovery of a corrupted/overwritten state file (idempotent)
aws s3api put-bucket-versioning --bucket "$STATE_BUCKET" \
    --versioning-configuration Status=Enabled --region "$STATE_REGION"
echo "✓ Versioning enabled on '$STATE_BUCKET'."
echo ""

# ============================================
# DISPLAY DEPLOYMENT INFO
# ============================================
echo "=========================================="
echo "  WELL LABS — Authentik SSO Deployment"
echo "=========================================="
echo "  Environment : ${ENVIRONMENT}"
if [ "$ACTION" = "destroy" ]; then
    echo "  Mode        : DESTROY"
else
    echo "  Mode        : DEPLOY (init → plan → apply)"
fi
echo "  State Bucket: s3://$STATE_BUCKET/$STATE_KEY"
echo "  Key Pair    : ${KEY_PAIR_NAME}"
echo "=========================================="
echo ""

# ============================================
# STEP 1: TERRAFORM INIT
# ============================================
echo "------------------------------------------"
echo "  STEP 1: terraform init (${ENVIRONMENT})"
echo "------------------------------------------"
echo ""
terraform init -reconfigure -input=false -backend-config="key=${STATE_KEY}"
echo ""
echo "✓ Terraform initialized successfully."
echo ""

# ============================================
# DESTROY MODE
# ============================================
if [ "$ACTION" = "destroy" ]; then
    echo "------------------------------------------"
    echo "  ⚠  DESTROY MODE"
    echo "------------------------------------------"
    echo ""
    echo "  This will PERMANENTLY DESTROY all resources in the [${ENVIRONMENT}] environment!"
    echo ""
    read -p "  Are you sure you want to DESTROY all resources? (yes/no): " CONFIRM_DESTROY
    echo ""

    if [ "$CONFIRM_DESTROY" = "yes" ]; then
        echo "→ Running terraform destroy..."
        echo ""
        terraform destroy -var-file="${ENV_FILE}" -var="key_bucket=${STATE_BUCKET}" -auto-approve
        echo ""
        echo "=========================================="
        echo "  ✓ Environment [${ENVIRONMENT}] DESTROYED!"
        echo "=========================================="
    else
        echo "  ✗ Destroy cancelled. No resources were removed."
        exit 0
    fi

    exit 0
fi

# ============================================
# DEPLOY MODE
# ============================================

# ============================================
# STEP 2: TERRAFORM PLAN
# ============================================
echo "------------------------------------------"
echo "  STEP 2: terraform plan"
echo "------------------------------------------"
echo ""
terraform plan -var-file="${ENV_FILE}" -var="key_bucket=${STATE_BUCKET}" -out=tfplan
echo ""

# ============================================
# STEP 3: CONFIRMATION PROMPT
# ============================================
echo "------------------------------------------"
echo "  STEP 3: Confirm Deployment"
echo "------------------------------------------"
echo ""
echo "  Review the plan above carefully."
echo "  This will CREATE/UPDATE AWS resources for [${ENVIRONMENT}]!"
echo ""
read -p "  Do you want to confirm and apply? (yes/no): " CONFIRM_APPLY
echo ""

if [ "$CONFIRM_APPLY" = "yes" ]; then
    echo "------------------------------------------"
    echo "  STEP 4: terraform apply"
    echo "------------------------------------------"
    echo ""
    echo "→ Running terraform apply..."
    echo ""
    terraform apply tfplan
    rm -f tfplan
    echo ""
    echo "=========================================="
    echo "  ✓ Deployment completed!"
    echo "=========================================="
    echo ""
    
    # Save the break-glass SSH key OUTSIDE this (OneDrive-synced) folder
    KEY_DIR="$HOME/.ssh"
    KEY_FILE="$KEY_DIR/${KEY_PAIR_NAME}.pem"
    mkdir -p "$KEY_DIR" && chmod 700 "$KEY_DIR" 2>/dev/null || true
    (umask 077 && terraform output -raw private_key_pem > "$KEY_FILE")
    chmod 400 "$KEY_FILE" 2>/dev/null || true
    echo "  ✓ Break-glass SSH key saved to: $KEY_FILE (not in this repo folder)"
    echo "  ✓ Key copy in S3: $(terraform output -raw private_key_s3_uri)"
    echo ""
    echo "=========================================="
    echo "  CONNECT TO EC2 (SSM Session Manager):"
    echo "=========================================="
    echo "  $(terraform output -raw ssm_connect)"
    echo "  SSH: $(terraform output -raw ssh_connect)"
    echo "  Elastic IP (DNS A record): $(terraform output -raw elastic_ip)"
    echo "=========================================="
    echo ""
else
    echo "  ✗ Deployment cancelled. No changes were applied."
    exit 0
fi
