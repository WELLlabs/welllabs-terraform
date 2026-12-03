# Well Labs Urban Water – Terraform

Terraform for the Well Labs **Urban Water** application on AWS (region `ap-south-1`).
It creates one EC2 app host (Nginx + Flask backend + Node.js frontend + MongoDB)
with an Elastic IP, an S3 app bucket behind CloudFront, and CloudWatch logs.

There is **no CI/CD pipeline** in this project: application code is deployed to
the EC2 host by hand.

---

## Folder layout

```
deploy.sh                 ./deploy.sh [dev|prod] [destroy]
dev.tfvars / prod.tfvars  values per environment (local only, gitignored)
main.tf                   wires the modules together
variables.tf / outputs.tf
provider.tf / backend.tf  AWS provider, S3 remote state
userdata/install.sh       first-boot setup: CloudWatch agent, Python + Flask, MongoDB, Node.js 20
modules/
  security_group          EC2 SG: 80/443 public, 22 from my_ip
  iam                     EC2 role: S3, CloudWatch agent, SSM
  s3                      app data bucket
  cloudwatch              log groups (userdata, syslog, backend, frontend, mongodb)
  ec2                     app host + Elastic IP + SSH key pair
  cloudfront              CDN in front of the app bucket
```

State: `s3://<project_name>-terraform-state/Infra/<env>/terraform.tfstate`
(one state file per environment).

---

## Prerequisites

| Tool | Version |
|------|---------|
| Terraform | >= 1.5 |
| AWS CLI | v2, logged in to the target account (`aws sts get-caller-identity`) |
| Bash | Git Bash on Windows, or any Linux/macOS shell |

You also need:

- The **AMI ID** for the host (Ubuntu, with Nginx, the CodeDeploy agent and the
  CloudWatch agent pre-installed).
- Your **public IP** for SSH (`curl ifconfig.me`).

---

## First-time setup

Create `dev.tfvars` (and `prod.tfvars`) in this folder:

```hcl
aws_region   = "ap-south-1"
project_name = "well-labs-urban-water"   # also decides the state bucket name
environment  = "dev"

instance_type = "t3.small"               # default t3.medium
key_pair_name = "well-labs-urban-water-dev"
my_ip         = "<YOUR_IP>/32"           # never 0.0.0.0/0
ami_id        = "<AMI_ID>"

# Optional (defaults shown)
# backend_port       = 5000
# frontend_port      = 3000
# log_retention_days = 30
```

> `project_name` decides the state bucket (`<project_name>-terraform-state`)
> and the state file. Use `well-labs-urban-water` in **both** dev and prod.
> Using another project's name points Terraform at that project's state.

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

Useful outputs: `public_ip`, `ssh_command`, `app_bucket`, `ssh_key_s3_path`,
and the CloudWatch log group names.

---

## Connect to the EC2 host

```bash
aws s3 cp s3://well-labs-urban-water-terraform-state/Infra/<key_pair_name>.pem ~/.ssh/
chmod 400 ~/.ssh/<key_pair_name>.pem
ssh -i ~/.ssh/<key_pair_name>.pem ubuntu@<public_ip>
```

Store the key outside OneDrive. First-boot logs are in the userdata log group in CloudWatch.

---

## Deploy the application

The host is ready after first boot (Python + Flask, MongoDB, Node.js 20,
app directories created). Copy the code to the host, then start:

- the Flask backend on port `5000` (`backend_port`)
- the frontend on port `3000` (`frontend_port`)

and put Nginx in front of them on 80/443. Only 80, 443 and 22 are open in the
security group.

---

## Make a change

1. Edit the module, `main.tf` or the tfvars file.
2. Run `./deploy.sh dev` and read the plan. Look for `must be replaced`:
   replacing the EC2 instance loses the data on the host (including MongoDB).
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
- MongoDB runs on the host: back it up before any change that replaces the instance.
