# data-platform-infra

Terraform for the Data Platform on AWS. Deployment files (buildspecs, CodeDeploy appspec and hooks, compose file, Nginx site) live in the application repo under `data-platform/deployment/`.

See [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md) for the full guide.

## Layout

```
deploy.sh                  ./deploy.sh [dev|prod] [destroy]: state bucket, init, plan, confirm, apply
environments/
  dev/  prod/              main.tf (wiring only), variables.tf, outputs.tf, provider.tf, backend.tf, terraform.tfvars
modules/
  security_group           EC2 SG (HTTPS from CloudFront only), Batch SG, RDS access rules
  s3                       frontend bucket + pipeline artifacts bucket
  cloudfront               / -> S3, /api and /titiler -> EC2
  ecr                      conversion image repository
  cloudwatch               log groups (Batch, CodeBuild)
  secrets_manager          batch-env secret (value set manually)
  iam                      EC2, Batch, CodeBuild, CodeDeploy, CodePipeline roles
  ec2                      app host (Ubuntu 24.04, SSM only) + Elastic IP
  batch                    Fargate compute environment, queue, job definition
  pipeline                 GitHub connection, 4 CodeBuild projects, CodeDeploy, 2 pipelines
ec2/user-data.sh           first boot of the EC2 host
docs/                      DEPLOYMENT.md, APP_CHANGES.md, VISUALIZATION_BATCH_PLAN.md
```

## Deploy

```bash
./deploy.sh dev          # or prod
```
