# 0002. Secrets in SSM Parameter Store, delivered by External Secrets Operator

- Status: accepted
- Date: 2026-12-12

## Context
All secrets (SECRET_KEY, PostgreSQL admin/app_rw/app_ro passwords, Grafana admin) must live in a
cloud secret manager and reach pods without being copied by hand, and a rotation must be shown.

## Decision
- Store them as **SSM Parameter Store SecureString** under `/dv-angelina-ivleva-2696/`. Terraform
  creates placeholders (`CHANGE_ME`, `ignore_changes = [value]`); `ops/set-secrets.sh` writes the
  real values, so values never enter Terraform state or git.
- **External Secrets Operator** with a `ClusterSecretStore` uses the node's instance role (IMDSv2,
  hop limit 2) to read them, and syncs Kubernetes Secrets every minute.
- The app reads them as files (`SECRET_KEY_FILE`, `DB_PASSWORD_FILE`). The `db-roles` Job applies DB
  passwords with `ALTER ROLE` on every deploy, which is how a rotation reaches PostgreSQL.

## Alternatives
- **Secrets Manager:** $0.40/secret/month and built-in rotation lambdas; Parameter Store standard
  tier is free and enough here.
- **A CI job that runs `kubectl create secret`:** simpler, but secrets pass through CI and drift.
- **Sealed Secrets / SOPS in git:** encrypted secrets in git, not a cloud secret manager.

## Consequences
- No credentials in the cluster for reading secrets; access is limited by IAM to this prefix.
- Rotation = `ops/set-secrets.sh rotate <name>` → ESO syncs within 1 min → redeploy runs the
  `db-roles` Job and restarts pods.
