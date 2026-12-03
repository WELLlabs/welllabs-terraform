# Well Labs Water Accounting – Terraform

Terraform for the Well Labs **Water Accounting** application on AWS (region `ap-south-1`).
It creates one EC2 app host (Nginx + Django + PostgreSQL + Node.js) with
an Elastic IP, an S3 bucket behind CloudFront, Secrets Manager, CloudWatch logs,
and a CI/CD pipeline that deploys the app from GitHub to the EC2 host.

---

## Folder layout

```
deploy.sh                 ./deploy.sh [dev|prod] [destroy]
dev.tfvars / prod.tfvars  values per environment (local only, gitignored)
main.tf                   wires the modules together
variables.tf / outputs.tf
provider.tf / backend.tf  AWS provider, S3 remote state
userdata/install.sh       first-boot setup of the EC2 host
modules/
  security_group          EC2 SG: 80/443 public, 22 from my_ip
  iam                     EC2, CodeBuild, CodeDeploy, CodePipeline roles
  ec2                     app host + Elastic IP + SSH key pair
  secrets_manager         <project>/<env>/app-config secret (values set by hand)
  s3                      pipeline artifacts bucket + app bucket
  pipeline                CodePipeline: GitHub -> CodeBuild -> CodeDeploy
  cloudwatch              log groups (syslog, userdata)
  cloudfront              CDN in front of the app bucket
```

State: `s3://well-labs-water-accounting-product-terraform-state/Infra/<env>/terraform.tfstate`
(one state file per environment).

---

## Prerequisites

| Tool | Version |
|------|---------|
| Terraform | >= 1.5 |
| AWS CLI | v2, logged in to the target account (`aws sts get-caller-identity`) |
| Bash | Git Bash on Windows, or any Linux/macOS shell |

You also need:

- A **GitHub connection** (CodeStar / CodeConnections) in *Available* state.
- The **AMI ID** used for the host. The AMI must already have PostgreSQL,
  Nginx, the CodeDeploy agent and the CloudWatch agent installed.
- Your **public IP** for SSH (`curl ifconfig.me`).

---

## First-time setup

Create `dev.tfvars` (and `prod.tfvars`) in this folder:

```hcl
aws_region   = "ap-south-1"
project_name = "well-labs-water-accounting-product"   # must match the bucket in backend.tf
environment  = "dev"

instance_type = "t3.small"
key_pair_name = "well-labs-water-accounting-product-key-pair-dev"
my_ip         = "<YOUR_IP>/32"           # never 0.0.0.0/0
ami_id        = "<AMI_ID>"

github_owner  = "WELLlabs"
github_repo   = "welllabs-water-account-app"
github_branch = "dev"                    # prod: the release branch

codestar_connection_arn = "arn:aws:codeconnections:<REGION>:<ACCOUNT_ID>:connection/<ID>"
```

> `project_name` decides the state bucket name (`<project_name>-terraform-state`).
> It must match the `bucket` in `backend.tf`.

---

## Deploy

Run from this folder:

```bash
./deploy.sh dev      # or prod
```

The script:

1. Creates the state bucket `<project_name>-terraform-state` if it does not exist.
2. Runs `terraform init` with key `Infra/<env>/terraform.tfstate`.
3. Runs `terraform plan` and shows it.
4. Asks **"Do you want to confirm and apply? (yes/no)"**. Type `yes` to apply.

---

## After the first deploy

1. **Fill the app secret** in Secrets Manager: `well-labs-water-accounting-product/<env>/app-config`
   (JSON key/value). CodeBuild gets its ARN and writes the app's env file from it.
2. **Run the pipeline**: push to `github_branch`, or click *Release change* on
   the pipeline (`terraform output pipeline_name`).
   The app repo must contain `devops/buildspec.yml` and a CodeDeploy `appspec.yml`.
3. **DNS** (if used): point your domain's A record to `terraform output public_ip`.

---

## Connect to the EC2 host

```bash
aws s3 cp s3://well-labs-water-accounting-product-terraform-state/Infra/<key_pair_name>.pem ~/.ssh/
chmod 400 ~/.ssh/<key_pair_name>.pem
ssh -i ~/.ssh/<key_pair_name>.pem ubuntu@<public_ip>
```

Store the key outside OneDrive. First-boot logs are in the userdata log group in CloudWatch.

---

## Make a change

1. Edit the module, `main.tf` or the tfvars file.
2. Run `./deploy.sh dev` and read the plan. Look for `must be replaced`:
   replacing the EC2 instance causes downtime and data loss on the host.
3. When dev is good, run `./deploy.sh prod`.

---

## Destroy an environment

```bash
./deploy.sh dev destroy
```

Type `yes` to confirm. This **permanently deletes** the environment's resources.
The state bucket stays.

---

## Security notes

- Never commit `*.tfvars`, `*.tfstate`, `tfplan` or `*.pem`. They are in `.gitignore`.
- Set `my_ip` to your own `/32` address. Do not open SSH to `0.0.0.0/0`.
- Keep app secrets only in Secrets Manager.
