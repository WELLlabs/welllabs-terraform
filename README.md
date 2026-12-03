# Well Labs – Terraform Infrastructure

Terraform for the Well Labs applications on AWS (region `ap-south-1`).
Each folder is a separate project with its own state, `deploy.sh` and README.

| Folder | What it deploys | CI/CD |
|--------|-----------------|-------|
| [Authentik_SSO_terraform](Authentik_SSO_terraform/terraform/README.md) | Authentik SSO on EC2 (Docker), uses existing RDS | No |
| [Data_platform_terraform](Data_platform_terraform/terraform/README.md) | Data Platform: EC2, CloudFront + S3, AWS Batch, ECR | Yes (frontend + backend pipelines) |
| [DDA_product_terraform](DDA_product_terraform/terraform/README.md) | DDA app on EC2, S3 + CloudFront | Yes |
| [Solution_explorer_product_terraform](Solution_explorer_product_terraform/terraform/README.md) | Solution Explorer app on EC2, S3 + CloudFront | Yes |
| [Water_accounting_terraform](Water_accounting_terraform/terraform/README.md) | Water Accounting app on EC2, S3 + CloudFront | Yes |
| [Well_labs_urben_water_terrafrom](Well_labs_urben_water_terrafrom/terraform/README.md) | Urban Water app on EC2, S3 + CloudFront | No (manual deploy) |

## Quick start

```bash
cd <Project>/terraform
# create the tfvars file (see the project README)
./deploy.sh dev            # plan, confirm, apply
./deploy.sh dev destroy    # remove the environment
```

Requirements: Terraform, AWS CLI v2 logged in to the target account, and Bash
(Git Bash on Windows).

## Rules

- `*.tfvars`, `*.tfstate`, `tfplan`, `*.pem` and `.terraform/` are gitignored. Never commit them.
- Always deploy to `dev` first, read the plan, then deploy to `prod`.
- Keep secrets in AWS Secrets Manager, not in tfvars or code.
- SSH only from your own `/32` IP, never `0.0.0.0/0`.
