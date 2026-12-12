# Shared settings for the ops scripts (sourced, not run).
PREFIX="${PREFIX:-dv-angelina-ivleva-2696}"
NS="${NS:-$PREFIX}"
REGION="${AWS_REGION:-eu-central-1}"
BACKUP_BUCKET="${BACKUP_BUCKET:-$PREFIX-backups}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
die() { echo "error: $*" >&2; exit 1; }
need() { for c in "$@"; do command -v "$c" >/dev/null || die "$c is required"; done; }
