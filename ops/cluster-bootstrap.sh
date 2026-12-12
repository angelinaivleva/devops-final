#!/usr/bin/env bash
# One-time cluster add-ons: External Secrets Operator (SSM -> Kubernetes Secrets).
# Idempotent; run from the laptop after ops/get-kubeconfig.sh.
#   ops/cluster-bootstrap.sh
set -euo pipefail
source "$(dirname "$0")/lib.sh"
[[ $# -eq 0 ]] || { echo "usage: $0" >&2; exit 2; }
need kubectl helm

ESO_VERSION="2.15.0"
helm repo add external-secrets https://charts.external-secrets.io >/dev/null
helm repo update external-secrets >/dev/null
helm upgrade --install external-secrets external-secrets/external-secrets \
  --namespace external-secrets --create-namespace --version "$ESO_VERSION" --wait
echo "external-secrets $ESO_VERSION installed"
