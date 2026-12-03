# Well Labs Data Platform – Terraform

Terraform for the Well Labs Data Platform on AWS (region `ap-south-1`).
It creates the EC2 app host, CloudFront + S3 frontend, AWS Batch (Fargate) for
conversion jobs, ECR, Secrets Manager, CloudWatch logs and the CI/CD pipelines
(CodePipeline, CodeBuild, CodeDeploy).

The deployment files used by the pipelines (buildspecs, CodeDeploy `appspec.yml`
and hooks, docker-compose file, Nginx site) live in the **application repos**,
not here.

---

## Folder layout

```
deploy.sh                      ./deploy.sh [dev|prod] [destroy]
ec2/
  user-data.sh                 first-boot setup of the EC2 host
environments/
  dev/                         dev environment
  prod/                        prod environment
    main.tf                    wires the modules together
    variables.tf / outputs.tf
    provider.tf / backend.tf   AWS provider, S3 remote state
    terraform.tfvars.example   copy to terraform.tfvars and fill in
modules/
  security_group               EC2 SG (HTTPS from CloudFront only, SSH from my_ip), Batch SG, RDS access rule
  s3                           frontend bucket, pipeline artifacts bucket, app data bucket
  cloudfront                   /  -> S3 frontend,  /api and /titiler -> EC2
  ecr                          conversion image repository
  cloudwatch                   log groups (EC2, Batch, CodeBuild)
  secrets_manager              <project>-<env>-batch-env and <project>-<env>-backend-env secrets (values set by hand)
  iam                          roles for EC2, Batch, CodeBuild, CodeDeploy, CodePipeline
  ec2                          app host (Ubuntu) + Elastic IP + SSH key pair
  batch                        Fargate compute environment, job queue, job definition
  pipeline                     GitHub connection, CodeBuild projects, CodeDeploy, frontend + backend pipelines
```

Each environment has its **own state file**, so dev and prod never affect each other:
`s3://<STATE_BUCKET>/<project_name>/<env>/terraform.tfstate`

---

## Prerequisites

| Tool | Version |
|------|---------|
| Terraform | >= 1.10 (S3 native state locking) |
| AWS CLI | v2, logged in to the target account (`aws sts get-caller-identity`) |
| Bash | Git Bash on Windows, or any Linux/macOS shell |

You also need:

- A **CodeStar / CodeConnections GitHub connection** in the account, in *Available* state
  (create it in the console: Developer Tools → Settings → Connections).
- An **Ubuntu AMI ID** for `ap-south-1` (user-data uses `apt`).
- Your **public IP** for SSH (`curl ifconfig.me`).

---

## First-time setup

### 1. Create the tfvars file

```bash
cd Data_platform_terraform/terraform
cp environments/dev/terraform.tfvars.example environments/dev/terraform.tfvars
```

Edit `environments/dev/terraform.tfvars`:

| Variable | What to set |
|----------|-------------|
| `ami_id` | **Required.** Ubuntu AMI ID, e.g. `ami-xxxxxxxxxxxxxxxxx` |
| `my_ip` | Your IP as `<YOUR_IP>/32`. Never `0.0.0.0/0` |
| `instance_type` | dev: `t3.small` (or `t3.medium`), prod: `t3.large` |
| `github_branch` | Branch the pipelines build from (e.g. `dev`, `main`) |
| `codestar_connection_arn` | ARN of the GitHub connection from the prerequisites |
| `batch_environment` | Non-secret env vars for Batch jobs; replace `<NOREPLY_EMAIL>` |
| `manual_approval` | `true` adds an approval step before deploy (recommended for prod) |

Leave these commented out for the first run:

- `backend_origin_domain`: set it after the domain and TLS certificate are ready.
- `rds_security_group_id`: set it after the RDS database exists.
- `data_bucket_name`: set it only if you want to use an existing data bucket.

> `terraform.tfvars` is gitignored. Never commit it.

### 2. Check the state bucket

`environments/<env>/backend.tf` holds the state bucket name. `deploy.sh` reads it,
creates the bucket if it does not exist, and blocks public access on it.

---

## Deploy

Run from the `Data_platform_terraform/terraform` folder:

```bash
./deploy.sh dev      # dev
./deploy.sh prod     # prod
```

The script:

1. Checks or creates the S3 state bucket.
2. Runs `terraform init` with the environment's state key.
3. Runs `terraform plan` and shows it.
4. Asks **"Do you want to confirm and apply? (yes/no)"**. Type `yes` to apply.
5. Prints the outputs and saves the SSH key to `~/.ssh/<key_pair_name>.pem`.

Terraform providers are cached in `~/.terraform-data/` (outside OneDrive).

---

## After the first deploy

1. **Set the secrets** in Secrets Manager (JSON key/value). The names are in the outputs:
   - `backend_env_secret_name`: the backend `.env` values, written to
     `/opt/data-platform/.env` on every deploy. Set it before the first backend deploy.
   - `batch_env_secret_arn`: Batch job secrets (`POSTGRES_URL`, `SECRET`,
     `EMAIL_GATEWAY_KEY`). Set it before running conversion jobs.
2. **Point DNS**: create an A record for the backend origin domain to the
   `ec2_public_ip` output, then set `backend_origin_domain` in tfvars and run
   `./deploy.sh <env>` again.
3. **RDS** (if used): set `rds_security_group_id` in tfvars and run
   `./deploy.sh <env>` again.
4. **Run the pipelines**: push to `github_branch`, or release a change in
   CodePipeline (names are in the `pipelines` output).

Useful outputs:

```bash
cd environments/dev
export TF_DATA_DIR="$HOME/.terraform-data/data-platform-dev"
terraform output                  # all outputs
terraform output -raw site_url    # CloudFront URL
terraform output -raw ssh_connect # SSH command
```

---

## Connect to the EC2 host

```bash
ssh -i ~/.ssh/<key_pair_name>.pem ubuntu@<ec2_public_ip>
```

SSH is allowed only from `my_ip`. If your IP changes, update `my_ip` and run
`./deploy.sh <env>` again. A copy of the key is kept in the state bucket
(`private_key_s3_uri` output).

First-boot logs: `/var/log/cloud-init-output.log` on the host, and the
userdata log group in CloudWatch.

---

## Make a change

1. Edit the module or the environment's `main.tf` / `terraform.tfvars`.
2. Run `./deploy.sh dev` and read the plan carefully.
3. When dev is good, apply the same change to prod: `./deploy.sh prod`.

Look for `must be replaced` in the plan. Replacing the EC2 instance or
security group causes downtime.

---

## Destroy an environment

```bash
./deploy.sh dev destroy
```

Type `yes` to confirm. This **permanently deletes** all resources of that
environment. The state bucket and secrets (7-day recovery window) remain.

---

## Security notes

- Never commit `terraform.tfvars`, `*.tfstate`, `tfplan` or `*.pem`. They are in `.gitignore`.
- Keep secrets only in Secrets Manager, never in tfvars or code.
- The state bucket holds the state and the SSH key: keep it private and encrypted.
- EC2 uses IMDSv2 and an encrypted root volume; Nginx accepts traffic only from CloudFront.
