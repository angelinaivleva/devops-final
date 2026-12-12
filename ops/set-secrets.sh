#!/usr/bin/env bash
# Sets real secret values in SSM Parameter Store (the placeholders are created by Terraform).
# Generated passwords satisfy the variant policy: >= 12 chars with upper, lower, digit and symbol.
#
#   ops/set-secrets.sh init            fill every parameter that still holds CHANGE_ME
#   ops/set-secrets.sh rotate <name>   replace one secret, e.g. rotate db-app-rw-password
#
# Values are never printed. Uses your AWS CLI profile (AWS_PROFILE).
set -euo pipefail

PREFIX="${PREFIX:-dv-angelina-ivleva-2696}"
REGION="${AWS_REGION:-eu-central-1}"
NAMES=(secret-key postgres-admin-password db-app-rw-password db-app-ro-password grafana-admin-password)

usage() {
  sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
}

gen() {
  # 32 random chars + a fixed-class suffix so every policy rule is always met.
  local base
  base="$(head -c 48 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 32)"
  printf '%sAa1#' "$base"
}

param() { echo "/${PREFIX}/$1"; }

put() {
  aws ssm put-parameter --region "$REGION" --name "$(param "$1")" --type SecureString \
    --overwrite --value "$2" >/dev/null
  echo "set $(param "$1")"
}

[[ $# -ge 1 ]] || usage
command -v aws >/dev/null || { echo "aws CLI is required" >&2; exit 2; }

case "$1" in
  init)
    for n in "${NAMES[@]}"; do
      current="$(aws ssm get-parameter --region "$REGION" --name "$(param "$n")" --with-decryption \
        --query Parameter.Value --output text)"
      if [[ "$current" == "CHANGE_ME" ]]; then
        if [[ "$n" == "secret-key" ]]; then put "$n" "$(gen)$(gen)"; else put "$n" "$(gen)"; fi
      else
        echo "keep $(param "$n") (already set)"
      fi
    done
    ;;
  rotate)
    [[ $# -eq 2 ]] || usage
    printf '%s\n' "${NAMES[@]}" | grep -qx "$2" || { echo "unknown secret: $2" >&2; exit 1; }
    put "$2" "$(gen)"
    ;;
  *)
    usage
    ;;
esac
