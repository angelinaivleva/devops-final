#!/usr/bin/env bash
# Runs a database backup now (same job as the nightly CronJob) and lists the bucket.
#   ops/backup.sh
set -euo pipefail
source "$(dirname "$0")/lib.sh"
[[ $# -eq 0 ]] || { echo "usage: $0" >&2; exit 2; }
need kubectl aws
JOB="$PREFIX-db-backup-manual-$(date -u +%Y%m%d%H%M%S)"
kubectl -n "$NS" create job "$JOB" --from=cronjob/"$PREFIX-db-backup"
kubectl -n "$NS" wait --for=condition=complete job/"$JOB" --timeout=300s \
  || { kubectl -n "$NS" logs job/"$JOB" --all-containers || true; die "backup job failed"; }
kubectl -n "$NS" logs job/"$JOB" --all-containers
aws s3 ls "s3://$BACKUP_BUCKET/postgres/" --region "$REGION" | tail -5
