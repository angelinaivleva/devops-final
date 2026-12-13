# Thesis Topics — dv-angelina-ivleva-2696 campus platform

CSS4003 DevOps 2 final project (Narxoz University). A small web service for
**thesis topics** (title, description, optional attachment), deployed and
operated on a production-style AWS platform: Terraform, k3s, self-hosted
PostgreSQL, secrets in SSM Parameter Store, CI/CD with security gates,
Prometheus/Grafana monitoring and Loki logging.

| | |
| Live app | http://18.193.252.9/ (offline now: the platform was destroyed after the demo, see the video) |
| Grafana | http://18.193.252.9/grafana (offline now, screenshots in the report) |
| Grafana | http://18.193.252.9/grafana |
| Demo video | [youtu.be/FHyFRfhn5bo](https://youtu.be/FHyFRfhn5bo) (4:40, subtitled) |
| Report | _PDF submitted separately_ |

Built from the course template
[weeebdev-edu/css4003-final-project](https://github.com/weeebdev-edu/css4003-final-project).

## My variant

| Field | Value | Where it is applied |
|---|---|---|
| theme | Thesis topics | [`k8s/app/configmap.yaml`](k8s/app/configmap.yaml) `APP_NAME`, this README |
| resource_prefix | `dv-angelina-ivleva-2696` | every name in [`terraform/`](terraform/) and [`k8s/`](k8s/) |
| vpc_cidr | `10.70.0.0/16` | [`terraform/variables.tf`](terraform/variables.tf), [`terraform/network.tf`](terraform/network.tf) |
| db_engine | postgresql | [`k8s/postgres/statefulset.yaml`](k8s/postgres/statefulset.yaml) (PostgreSQL 18, self-hosted) |
| clickhouse_required | no | not deployed |
| cluster | k3s-1-node | [`terraform/compute.tf`](terraform/compute.tf) + [`cloud-init`](terraform/cloud-init.yaml.tftpl) |
| logging_stack | loki-alloy | [`monitoring/loki.yaml`](monitoring/loki.yaml), [`monitoring/alloy.yaml`](monitoring/alloy.yaml) |
| password_min_length | 12 | `passwordcheck.min_password_length=12` in the [StatefulSet](k8s/postgres/statefulset.yaml), [`check-policy.sh`](k8s/postgres/configmap.yaml), [CI job](ops/check-password-policy.sh) |
| password_require_symbol | yes | [`check-policy.sh`](k8s/postgres/configmap.yaml), [CI job](ops/check-password-policy.sh), [`ops/set-secrets.sh`](ops/set-secrets.sh) |
| hpa_cpu_target | 60 % | [`k8s/app/hpa.yaml`](k8s/app/hpa.yaml) |
| alert_error_rate_pct | 2 % | [`k8s/monitoring/alert-rules.yaml`](k8s/monitoring/alert-rules.yaml) `CampusHighErrorRate` |
| alert_p95_ms | 400 ms | [`k8s/monitoring/alert-rules.yaml`](k8s/monitoring/alert-rules.yaml) `CampusHighLatencyP95` |
| backup_cron_utc | `11 2 * * *` | [`k8s/backup/cronjob.yaml`](k8s/backup/cronjob.yaml) |
| backup_retention_days | 30 | [`terraform/storage.tf`](terraform/storage.tf) lifecycle rule |

## Architecture

```mermaid
flowchart LR
  user([Users]) -->|HTTP 80/443| eip[Elastic IP]
  dev([Admin laptop]) -->|6443 from admin IP only| eip
  subgraph aws[AWS eu-central-1]
    subgraph vpc[VPC 10.70.0.0/16]
      subgraph pub[Public subnet 10.70.1.0/24]
        eip --> traefik
        subgraph node[EC2 m7i-flex.large: k3s single node]
          traefik[Traefik ingress] --> app[app Deployment<br/>2-5 pods, HPA 60 %]
          traefik --> grafana[Grafana]
          app --> pg[(PostgreSQL 18<br/>StatefulSet + PVC<br/>ClusterIP only)]
          eso[External Secrets] --> app
          prom[Prometheus + Alertmanager] -.scrape.-> app
          prom -.-> pgexp[postgres-exporter]
          alloy[Alloy] --> loki[(Loki)]
          grafana --> prom
          grafana --> loki
          backup[backup CronJob 02:11 UTC]
        end
      end
      priv[Private subnet 10.70.2.0/24<br/>no internet route]
    end
    ssm[(SSM Parameter Store<br/>SecureString)] --> eso
    ecr[(ECR)] --> node
    s3b[(S3 backups<br/>30-day expiry)]
    s3f[(S3 attachments)]
    backup --> s3b
    app --> s3f
  end
  gh[GitHub Actions] -->|OIDC role, no keys| ecr
  gh -->|SSM Run Command: deploy| node
```

- **Public:** only Traefik on 80/443. The Kubernetes API (6443) is open to the admin IP only; there is no SSH (SSM Session Manager instead).
- **Private:** PostgreSQL has a ClusterIP Service only and no port in the security group, so it is unreachable from the internet.
- **Identity:** the node uses an instance profile (ECR pull, own SSM parameters, the two buckets); CI uses a GitHub OIDC role. No access keys exist on the node, in pods or in GitHub.

## Repository layout

```
app/                      the FastAPI service (from the template)
terraform/                AWS: VPC, security group, k3s VM + cloud-init, ECR, S3, SSM, IAM/OIDC
terraform-bootstrap/      the S3 bucket for Terraform state (applied once)
k8s/                      Kustomize: app, PostgreSQL, External Secrets, backups (ops/deploy.sh applies it)
k8s/jobs/db-roles.yaml    roles admin / app_rw / app_ro + schema, re-run on every deploy
k8s/monitoring/           ServiceMonitor, alert rules, Grafana dashboard JSON
monitoring/               Helm values: kube-prometheus-stack, postgres-exporter, Loki, Alloy
ops/                      deploy, backup, restore, healthcheck, secrets, kubeconfig, installers
.github/workflows/        ci (gates), cd (main), release (tags, approval), rollback
docs/adr/                 architecture decision records
```

## Deploy from zero

Prerequisites: AWS CLI profile with admin rights (`AWS_PROFILE`), Terraform, kubectl, helm.

```bash
# 1. state bucket (once)
cd terraform-bootstrap && terraform init && terraform apply && cd ..
# 2. platform
cd terraform && cp backend.hcl.example backend.hcl
echo "admin_cidr = \"$(curl -s https://checkip.amazonaws.com)/32\"" > terraform.tfvars
terraform init -backend-config=backend.hcl && terraform apply && cd ..
# 3. real secret values into SSM
./ops/set-secrets.sh init
# 4. cluster access and add-ons (wait ~3 min for cloud-init)
./ops/get-kubeconfig.sh
./ops/cluster-bootstrap.sh
# 5. GitHub: variables AWS_ROLE_ARN (terraform output github_ci_role_arn) and K3S_INSTANCE_ID,
#    environments "staging" and "prod" (prod with required reviewer)
# 6. deploy: push/merge to main (cd workflow), or by hand on any image tag in ECR
# 7. monitoring and logging
./ops/install-observability.sh
```

## CI/CD

| Workflow | Trigger | Does |
|---|---|---|
| [`ci`](.github/workflows/ci.yml) | every PR and main | ruff + pytest, gitleaks (full history), pip-audit, image build + Trivy (HIGH/CRITICAL), Trivy IaC scan, password-policy check. All are required checks on `main`. |
| [`cd`](.github/workflows/cd.yml) | merge to main | build → push `:<git-sha>` to ECR → deploy (environment `staging`) |
| [`release`](.github/workflows/release.yml) | tag `vX.Y.Z` | tag the image `:vX.Y.Z`, GitHub Release, deploy to `prod` after approval |
| [`rollback`](.github/workflows/rollback.yml) | manual | redeploy any existing tag |

## Rollback

One workflow run: **Actions → rollback → Run workflow → tag** (e.g. `v0.1.0` or a git SHA), then approve the `prod` environment.

Or from the laptop, instantly to the previous ReplicaSet:

```bash
kubectl -n dv-angelina-ivleva-2696 rollout undo deployment/dv-angelina-ivleva-2696-app
```

## Operations

| Task | Command |
|---|---|
| health check | `ops/healthcheck.sh http://<ip>` |
| backup now | `ops/backup.sh` (the CronJob runs daily at 02:11 UTC) |
| restore latest backup | `ops/restore.sh` (or `ops/restore.sh campus-<timestamp>.sql.gz`) |
| collect report evidence (read-only) | `ops/collect-evidence.sh http://<ip> > evidence.txt` |
| rotate a secret | `ops/set-secrets.sh rotate db-app-rw-password`; wait 1 min (External Secrets refresh); re-run the `db-roles` Job (`kubectl -n dv-angelina-ivleva-2696 delete job dv-angelina-ivleva-2696-db-roles; kubectl apply -f k8s/jobs/db-roles.yaml`) to set the new password in PostgreSQL; then `kubectl -n dv-angelina-ivleva-2696 rollout restart deploy/dv-angelina-ivleva-2696-app` (zero downtime, 2 replicas + PDB) |
| stop / start the node (save credits) | `aws ec2 stop-instances --instance-ids $(terraform -chdir=terraform output -raw instance_id)` / `start-instances` |
| shell on the node | `aws ssm start-session --target <instance-id>` (needs the Session Manager plugin) |

## Troubleshooting: the app is down

1. **From outside:** `ops/healthcheck.sh http://<ip>`, or `curl -i http://<ip>/readyz`. A 503 shows which check fails (`db` or `storage`).
2. **Is the node up?** `aws ssm describe-instance-information --query 'InstanceInformationList[].PingStatus'`; if stopped, `aws ec2 start-instances ...`.
3. **Pods:** `kubectl -n dv-angelina-ivleva-2696 get pods -o wide` → `kubectl describe pod <pod>` (events: image pull, probes, OOMKilled) → `kubectl logs <pod> --previous`.
4. **Rollout stuck?** `kubectl -n dv-angelina-ivleva-2696 rollout status deploy/dv-angelina-ivleva-2696-app`; roll back if the new version is bad.
5. **ImagePullBackOff:** the ECR token secret: `kubectl -n dv-angelina-ivleva-2696 get secret ecr-pull`; on the node `sudo systemctl start ecr-pull-secret.service`.
6. **Secrets:** `kubectl -n dv-angelina-ivleva-2696 get externalsecret` must show `SecretSynced`.
7. **Database:** `kubectl -n dv-angelina-ivleva-2696 exec -it dv-angelina-ivleva-2696-postgres-0 -- pg_isready -U admin`.
8. **On the node** (SSM session): `sudo systemctl status k3s`, `sudo journalctl -u k3s --since "10 min ago"`, `ss -tlnp`, `df -h`, `free -m`.
9. **Logs of one request:** Grafana → Explore → Loki: `{namespace="dv-angelina-ivleva-2696", container="app"} | json | request_id="<id from the x-request-id header>"`.

## Monitoring and logging

- Grafana dashboard **dv-angelina-ivleva-2696 campus platform** ([JSON](k8s/monitoring/dashboards/campus-platform.json)): RED, pods/HPA/restarts, node CPU/memory/disk, PostgreSQL, app logs.
- Alerts ([rules](k8s/monitoring/alert-rules.yaml)): 5xx > 2 %, p95 > 400 ms, app down, pod restarts, DB down, disk > 85 %.
- Retention: Prometheus 7 days / 4 GB, Loki 7 days. Seven days cover any incident during the project and the defence while fitting the node's 30 GB disk.

## Decisions

See [docs/adr/](docs/adr/): k3s on one VM, secrets via External Secrets, Loki + Alloy, backups to S3 with lifecycle, deploys through SSM instead of an open Kubernetes API.

## Cost

See [docs/cost.md](docs/cost.md).

## Local development

### What the app does

- Stores **items** (title, description) in a relational database:
  **PostgreSQL** or **MySQL**.
- Stores **attachments** in object storage: a local folder, **Amazon S3** or
  **Google Cloud Storage**.
- Optionally records every write as an event in **ClickHouse** (analytics).
- Exposes **health checks**, **Prometheus metrics** and **JSON logs**.
- Has a **password policy checker** you can use in your security checks.

### Run it locally (5 minutes)

You need Docker with Compose.

```bash
cp .env.example .env            # edit the values; never commit .env
docker compose up --build       # app + PostgreSQL
curl localhost:8000/readyz      # {"ready":true,...}
curl -X POST localhost:8000/api/items -H 'content-type: application/json' -d '{"title":"hello"}'
```

Other local setups:

```bash
# MySQL instead of PostgreSQL: switch DB_URL in .env to the mysql line, then
docker compose --profile mysql up --build
# ClickHouse analytics: uncomment CLICKHOUSE_URL in .env, then
docker compose --profile clickhouse up --build
# Prometheus (:9090) + Grafana (:3000, admin / GRAFANA_ADMIN_PASSWORD) with a ready dashboard
docker compose --profile monitoring up --build
# Port already taken on your machine? APP_PORT=8080 GRAFANA_PORT=3300 docker compose ...
```

Run the tests and the linter without Docker:

```bash
make venv && make test && make lint
```

### Configuration (environment variables)

Every setting is an environment variable. **Any secret can instead be read from
a file**: set `NAME_FILE=/path/to/file` (this is how Kubernetes and Docker
secrets are mounted).

| Variable | Required | Example / default | Meaning |
|---|---|---|---|
| `SECRET_KEY` | **yes** | 48 random chars | App secret. The app refuses to start if it's missing or shorter than 32 characters. |
| `DB_URL` | **yes** | `postgresql+psycopg://app_rw:${DB_PASSWORD}@db:5432/campus` | Database. Use `mysql+pymysql://...` for MySQL. |
| `DB_PASSWORD` | if `DB_URL` has `${DB_PASSWORD}` | from your secret manager | Filled into `DB_URL` and URL-encoded by the app. |
| `CLICKHOUSE_URL` | no | `clickhouse://analytics:PW@clickhouse:8123/campus` | Enables the ClickHouse events table. |
| `STORAGE_BACKEND` | no | `local` · `s3` · `gcs` | Where attachments go. |
| `BUCKET` | for s3/gcs | `ivanov-230103-files` | Bucket name (or a folder for `local`). |
| `APP_NAME` | no | `campus-app` | Shown on the home page. |
| `APP_OWNER` | no | `Ivanov Ivan (230103001)` | **Put your name and ID here.** Shown on `/` and `/info`. |
| `APP_VERSION`, `GIT_SHA` | no | set by your CI | Shown on `/info`; useful to prove which release is running. |
| `LOG_LEVEL`, `LOG_FORMAT` | no | `INFO`, `json` | Logging. Keep JSON in production. |
| `PASSWORD_MIN_LENGTH` | no | `12` | Used by the password checker. |

Cloud credentials are **not** configured here. boto3 (AWS) and
google-cloud-storage (GCP) use their default credential chains: an instance
role or service account in the cloud, `AWS_ENDPOINT_URL` for local emulators.
Never put access keys in the image, the repo or `.env` files you commit.

### Endpoints

| Method & path | What it does |
|---|---|
| `GET /` | HTML page with app name, owner, version and the host that served it |
| `GET /info` | JSON: version, git sha, hostname, db engine, storage backend |
| `GET /healthz` | Liveness: the process is up (no dependencies checked) |
| `GET /readyz` | Readiness: database and storage reachable, else **503** |
| `GET /metrics` | Prometheus: `http_requests_total`, `http_request_duration_seconds`, `items_total`, `db_up` |
| `GET/POST /api/items` | List (with `limit`, `offset`) / create items |
| `GET/PUT/DELETE /api/items/{id}` | Read / update / delete one item |
| `POST/GET /api/items/{id}/attachment` | Upload / download a file (multipart field `file`, max 10 MB) |
| `POST /api/admin/check-password` | `{"password": "..."}` → which policy rules pass |

Interactive API docs: `http://localhost:8000/docs`.

