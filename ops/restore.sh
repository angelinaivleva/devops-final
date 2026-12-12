#!/usr/bin/env bash
# Restores the database from a backup in S3 (default: the newest one).
# The dump contains DROP ... IF EXISTS, so existing data is replaced.
#   ops/restore.sh [backup-file-name]   e.g. ops/restore.sh campus-20261213T021100Z.sql.gz
set -euo pipefail
source "$(dirname "$0")/lib.sh"
[[ $# -le 1 ]] || { echo "usage: $0 [backup-file-name]" >&2; exit 2; }
need kubectl aws
FILE="${1:-$(aws s3 ls "s3://$BACKUP_BUCKET/postgres/" --region "$REGION" | awk '{print $4}' | sort | tail -1)}"
[[ -n "$FILE" ]] || die "no backups found in s3://$BACKUP_BUCKET/postgres/"
POD="$PREFIX-postgres-0"

echo "restoring $FILE into $POD"
aws s3 cp "s3://$BACKUP_BUCKET/postgres/$FILE" - --region "$REGION" | gunzip \
  | kubectl -n "$NS" exec -i "$POD" -- sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" psql -v ON_ERROR_STOP=1 -q -U admin -d campus'
# re-apply grants (the dump restores tables without privileges for app roles)
kubectl -n "$NS" delete job "$PREFIX-db-roles" --ignore-not-found
kubectl apply -f "$REPO_ROOT/k8s/jobs/db-roles.yaml"
kubectl -n "$NS" wait --for=condition=complete job/"$PREFIX-db-roles" --timeout=300s
kubectl -n "$NS" exec "$POD" -- sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" psql -U admin -d campus -c "SELECT count(*) AS items FROM items;"'
echo "restore done"
