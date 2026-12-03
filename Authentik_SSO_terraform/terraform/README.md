# Well Labs Authentik SSO – Terraform

Terraform for the **Authentik** single sign-on server on AWS (region `ap-south-1`).
It creates one EC2 host (Ubuntu 24.04, t3.micro) with an Elastic IP. On first
boot the host installs Nginx + Certbot, Docker, the CloudWatch agent, and starts
Authentik with Docker Compose.

The PostgreSQL database is an **existing RDS instance**. Terraform does not
create or change it.

---

## Folder layout

```
deploy.sh                      ./deploy.sh [dev|prod] [destroy]
ec2/
  user-data.sh                 first-boot setup: swap, Nginx + Certbot, Docker, CloudWatch agent, compose up
environments/
  dev/  prod/
    main.tf                    wires the modules together
    variables.tf / outputs.tf
    provider.tf / backend.tf   AWS provider, S3 remote state
    terraform.tfvars.example   copy to terraform.tfvars and fill in
modules/
  security_group               EC2 SG: 443 public, 22 only if my_ip is set
  iam                          EC2 role: SSM + CloudWatch agent
  ec2                          host (30 GB gp3, encrypted) + Elastic IP + SSH key pair
  cloudwatch                   log groups (syslog, userdata, nginx)
```

The first-boot script also reads `nginx/authentik.conf` and the `docker/` files
from the `Authentik_SSO_terraform/` folder.

State: `s3://welllabs-terraform-authentik-state/authentik/<env>/terraform.tfstate`
(one state file per environment, S3 native locking).

---

## Prerequisites

| Tool | Version |
|------|---------|
| Terraform | >= 1.10 (S3 native state locking) |
| AWS CLI | v2 + Session Manager plugin, logged in to the target account |
| Bash | Git Bash on Windows, or any Linux/macOS shell |

You also need:

- An **Ubuntu 24.04 AMI ID** for `ap-south-1`.
- The **VPC of the existing RDS** (the EC2 must be in the same VPC).

---

## First-time setup

```bash
cd Authentik_SSO_terraform/terraform
cp environments/dev/terraform.tfvars.example environments/dev/terraform.tfvars
```

Edit `environments/dev/terraform.tfvars`:

| Variable | What to set |
|----------|-------------|
| `ami_id` | **Required.** Ubuntu 24.04 AMI ID |
| `my_ip` | `<YOUR_IP>/32` to allow SSH. Empty = no SSH, use SSM only (recommended) |
| `instance_type` | `t3.micro` (2 GB swap is added automatically) |
| `key_pair_name` | e.g. `welllabs-authentik-dev` |
| `vpc_id` | RDS VPC. Empty = default VPC |
| `subnet_id` | A **public** subnet in that VPC. Required when `vpc_id` is set |

> `terraform.tfvars` is gitignored. Never commit it.

---

## Deploy

Run from the `Authentik_SSO_terraform/terraform` folder:

```bash
./deploy.sh dev      # or prod
```

The script:

1. Checks or creates the state bucket and enables versioning on it.
2. Runs `terraform init` with key `authentik/<env>/terraform.tfstate`.
3. Runs `terraform plan` and shows it.
4. Asks **"Do you want to confirm and apply? (yes/no)"**. Type `yes` to apply.
5. Saves the break-glass SSH key to `~/.ssh/<key_pair_name>.pem` and prints the
   SSM command, SSH command and Elastic IP.

---

## After the first deploy

1. **RDS access**: add the `ec2_security_group_id` output as a source on port
   `5432` in the existing RDS security group (done by hand).
2. **DNS**: point the Authentik domain's A record to the `elastic_ip` output.
3. **App config**: connect to the host and put the real database details and
   secret key in `/opt/app/.env`, then restart the containers
   (`docker compose up -d` in `/opt/app`).
4. **HTTPS**: once DNS resolves, run `sudo certbot --nginx -d <AUTH_DOMAIN>` on the host.

Check first boot: `grep VERIFY /var/log/user-data.log` on the host, or the
userdata log group in CloudWatch.

---

## Connect to the EC2 host

SSM Session Manager (no open port needed):

```bash
aws ssm start-session --target <instance_id> --region ap-south-1
```

SSH (only if `my_ip` is set):

```bash
ssh -i ~/.ssh/<key_pair_name>.pem ubuntu@<elastic_ip>
```

---

## Make a change

1. Edit the module, the environment's `main.tf` or `terraform.tfvars`.
2. Run `./deploy.sh dev` and read the plan. Look for `must be replaced`.
3. When dev is good, run `./deploy.sh prod`.

The user-data script runs **only on first boot**. Later changes to
`ec2/user-data.sh`, `nginx/` or `docker/` must be applied on the host by hand.

---

## Destroy an environment

```bash
./deploy.sh dev destroy
```

Type `yes` to confirm. This **permanently deletes** the environment's EC2,
Elastic IP, security group, IAM role and log groups. RDS and the state bucket stay.

---

## Security notes

- Never commit `terraform.tfvars`, `*.tfstate`, `tfplan` or `*.pem`. They are in `.gitignore`.
- Prefer SSM over SSH. If you need SSH, use your own `/32`, never `0.0.0.0/0`.
- The state bucket holds the state and a copy of the SSH key: keep it private.
