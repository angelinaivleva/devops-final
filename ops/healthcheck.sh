#!/usr/bin/env bash
# Checks the app from outside (liveness, readiness, version) and, if kubectl works,
# the pods. Exit code 1 if anything is unhealthy.
#   ops/healthcheck.sh <base-url>   e.g. ops/healthcheck.sh http://3-120-1-2.sslip.io
set -euo pipefail
source "$(dirname "$0")/lib.sh"
[[ $# -eq 1 ]] || { echo "usage: $0 <base-url>" >&2; exit 2; }
need curl jq
URL="${1%/}"
fail=0

check() {
  local path="$1" code
  code="$(curl -s -o /tmp/healthcheck.out -w '%{http_code}' --max-time 5 "$URL$path" || echo 000)"
  if [[ "$code" == "200" ]]; then echo "ok   $path ($code)"; else echo "FAIL $path ($code)"; fail=1; fi
}
check /healthz
check /readyz
curl -fsS --max-time 5 "$URL/info" | jq -c '{version, git_sha, hostname, db_engine}' || fail=1

if command -v kubectl >/dev/null && kubectl version --request-timeout=5s >/dev/null 2>&1; then
  kubectl -n "$NS" get pods -o wide
  not_ready="$(kubectl -n "$NS" get pods --no-headers | awk '$3 != "Running" && $3 != "Completed"' | wc -l)"
  [[ "$not_ready" -eq 0 ]] || { echo "FAIL $not_ready pod(s) not running"; fail=1; }
fi
exit "$fail"
