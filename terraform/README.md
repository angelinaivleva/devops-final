# Terraform: AWS platform

Everything in the cloud is created here, in `eu-central-1`, with the variant
prefix `dv-angelina-ivleva-2696` on every name.

| File | Creates |
|---|---|
| `network.tf` | VPC `10.70.0.0/16`, public subnet `10.70.1.0/24`, private subnet `10.70.2.0/24` (no internet route), IGW, route tables, security group |
| `compute.tf` + `cloud-init.yaml.tftpl` | Ubuntu 24.04 VM (m7i-flex.large) with k3s installed by cloud-init, Elastic IP, IMDSv2, encrypted disk |
| `iam.tf` | Node instance role (SSM, ECR pull, own secrets, buckets) and GitHub Actions OIDC role (ECR push, deploy via SSM). No access keys anywhere |
| `registry.tf` | ECR repository (immutable tags, scan on push, lifecycle) |
| `storage.tf` | Backup bucket (expires after 30 days, variant) and attachments bucket; private, encrypted, versioned |
| `secrets.tf` | SSM SecureString placeholders; real values are set by `ops/set-secrets.sh` |

## Firewall rules

| Rule | Source | Port | Why |
|---|---|---|---|
| HTTP | 0.0.0.0/0 | 80 | Traefik ingress: the app URL |
| HTTPS | 0.0.0.0/0 | 443 | Traefik ingress |
| Kubernetes API | `admin_cidr` (your IP /32) | 6443 | `kubectl` from your laptop |
| everything else | — | — | denied: no SSH (Session Manager instead), PostgreSQL 5432 never exposed |

## Variables

| Name | Default | Meaning |
|---|---|---|
| `admin_cidr` | (required) | your public IP `/32` |
| `prefix` | `dv-angelina-ivleva-2696` | resource name prefix |
| `region` | `eu-central-1` | AWS region |
| `vpc_cidr` | `10.70.0.0/16` | VPC CIDR (variant) |
| `public_subnet_cidr` / `private_subnet_cidr` | `10.70.1.0/24` / `10.70.2.0/24` | subnets |
| `instance_type` | `m7i-flex.large` | k3s node (2 vCPU, 8 GB, free-tier eligible type) |
| `root_volume_gb` | `30` | node disk |
| `github_repository` | `angelinaivleva/dv-angelina-ivleva-2696-campus-platform` | repo trusted by the CI role (name form) |
| `github_repository_ids` | `angelinaivleva@239139820/...@1493984810` | same repo in the ID form of the OIDC `sub` claim |
| `backup_retention_days` | `30` | backup expiry (variant) |

Outputs: `public_ip`, `app_url`, `instance_id`, `vpc_id`, `vpc_cidr`, `subnets`,
`ecr_repository_url`, `backup_bucket`, `files_bucket`, `github_ci_role_arn`, `ssm_secret_path`.

## Apply from zero

```bash
# once: the state bucket
cd terraform-bootstrap && terraform init && terraform apply && cd ..

cd terraform
cp backend.hcl.example backend.hcl
cp terraform.tfvars.example terraform.tfvars   # put your IP in admin_cidr
terraform init -backend-config=backend.hcl
terraform plan -out tf.plan
terraform apply tf.plan
terraform plan          # must say "No changes"
```

State lives in the S3 bucket `dv-angelina-ivleva-2696-tfstate` (versioned,
encrypted, lockfile locking); nothing about state is committed to git.

## Destroy

```bash
cd terraform && terraform destroy
```
