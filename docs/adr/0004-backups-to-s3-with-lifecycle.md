# 0004. PostgreSQL backups: nightly pg_dump to S3 with a 30-day lifecycle

- Status: accepted
- Date: 2026-12-12

## Context
The variant requires backups at `11 2 * * *` UTC kept for 30 days, and a tested restore. PostgreSQL
is self-hosted in a StatefulSet on a single node, so the node's disk is a single point of failure.

## Decision
- A Kubernetes **CronJob** (`timeZone: Etc/UTC`, schedule `11 2 * * *`): an init container runs
  `pg_dump --clean --if-exists | gzip`, then an `aws-cli` container uploads it to
  `s3://dv-angelina-ivleva-2696-backups/postgres/` using the node's instance role.
- The bucket is private, encrypted and versioned; an S3 **lifecycle rule** (Terraform) expires
  objects after **30 days** and old versions after 1 day.
- `ops/backup.sh` runs the same job on demand; `ops/restore.sh` streams the newest (or a named)
  dump back into PostgreSQL and re-applies grants.

## Alternatives
- **EBS snapshots:** crash-consistent block copies, coarse, and harder to restore one database from.
- **pgBackRest / WAL archiving (PITR):** point-in-time recovery, but much more to operate than a
  small project needs.
- **Velero:** backs up Kubernetes objects and volumes; more moving parts.

## Consequences
- Recovery point objective is up to 24 h (plus manual backups before risky changes).
- Backups live outside the node and the cluster, so they survive `terraform destroy` of the node only
  if the bucket is kept; `force_destroy` is on to allow a clean teardown at the end of the course.
