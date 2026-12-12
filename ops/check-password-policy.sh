#!/usr/bin/env bash
# Checks the running app's password policy endpoint against this project's
# variant (password_min_length=12, password_require_symbol=yes).
# Fails (exit 1) if any weak password is accepted or any strong one rejected.
set -euo pipefail

usage() {
  echo "usage: $0 <base-url>   e.g. $0 http://localhost:8000" >&2
  exit 2
}
[[ $# -eq 1 ]] || usage
BASE_URL="${1%/}"
command -v curl >/dev/null || { echo "curl is required" >&2; exit 2; }
command -v jq >/dev/null || { echo "jq is required" >&2; exit 2; }

# Each weak example breaks exactly one rule of the variant policy.
WEAK=(
  "password123"        # common password
  "Sh0rt!pw"           # shorter than 12
  "NoSymbolHere2026"   # no symbol (variant requires one)
  "alllowercase#2026"  # no upper case
  "ALLUPPERCASE#2026"  # no lower case
  "NoDigits#Thesis"    # no digit
)
STRONG=(
  "Th3sis-Topics!2026"
  "Narx0z#Defence-26"
)

check() {
  curl -fsS -X POST "$BASE_URL/api/admin/check-password" \
    -H 'content-type: application/json' \
    -d "$(jq -nc --arg p "$1" '{password: $p}')" | jq -r '.ok'
}

fail=0
for p in "${WEAK[@]}"; do
  if [[ "$(check "$p")" == "true" ]]; then
    echo "FAIL weak password accepted: $p"; fail=1
  else
    echo "ok   weak password rejected: $p"
  fi
done
for p in "${STRONG[@]}"; do
  if [[ "$(check "$p")" == "true" ]]; then
    echo "ok   strong password accepted: $p"
  else
    echo "FAIL strong password rejected: $p"; fail=1
  fi
done

min_len="$(curl -fsS -X POST "$BASE_URL/api/admin/check-password" -H 'content-type: application/json' -d '{"password":"x"}' | jq -r '.min_length')"
if [[ "$min_len" != "12" ]]; then
  echo "FAIL app min_length is $min_len, variant requires 12"; fail=1
fi

exit "$fail"
