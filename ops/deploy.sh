#!/usr/bin/env bash
# Deploys the app at a given image (git SHA or semver tag) and waits for the rollout.
# Used by CD (through SSM on the node) and by hand. Rollback = deploy the previous tag,
# or: kubectl -n dv-angelina-ivleva-2696 rollout undo deploy/dv-angelina-ivleva-2696-app
#   ops/deploy.sh <tag> [version]   e.g. ops/deploy.sh 3f2a9c1 v1.2.0
set -euo pipefail
source "$(dirname "$0")/lib.sh"
[[ $# -ge 1 && $# -le 2 ]] || { echo "usage: $0 <image-tag> [version]" >&2; exit 2; }
need kubectl aws
TAG="$1"
VERSION="${2:-$TAG}"
[[ "$TAG" != "latest" ]] || die "never deploy 'latest'"

ACCOUNT="$(aws sts get-caller-identity --query Account --output text)"
IMAGE="$ACCOUNT.dkr.ecr.$REGION.amazonaws.com/$PREFIX-app"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp -r "$REPO_ROOT/k8s/." "$WORK/"
cat >> "$WORK/kustomization.yaml" <<YAML
    newTag: "$TAG"
patches:
  - target:
      kind: Deployment
      name: $PREFIX-app
    patch: |
      - op: add
        path: /spec/template/metadata/annotations
        value:
          campus/version: "$VERSION"
          campus/git-sha: "$TAG"
YAML
sed -i "s|newName: campus-app.*|newName: $IMAGE|" "$WORK/kustomization.yaml"

echo "deploying $IMAGE:$TAG ($VERSION)"
kubectl apply -k "$WORK"
# refresh the ECR pull secret now instead of waiting for the node's timer
if [[ -x /usr/local/bin/ecr-pull-secret.sh ]]; then /usr/local/bin/ecr-pull-secret.sh; else
  kubectl -n "$NS" create secret docker-registry ecr-pull --docker-server="$ACCOUNT.dkr.ecr.$REGION.amazonaws.com" \
    --docker-username=AWS --docker-password="$(aws ecr get-login-password --region "$REGION")" \
    --dry-run=client -o yaml | kubectl apply -f -
fi

kubectl -n "$NS" wait --for=condition=Ready externalsecret --all --timeout=120s
kubectl -n "$NS" rollout status statefulset/"$PREFIX-postgres" --timeout=300s
kubectl -n "$NS" delete job "$PREFIX-db-roles" --ignore-not-found
kubectl apply -f "$REPO_ROOT/k8s/jobs/db-roles.yaml"
kubectl -n "$NS" wait --for=condition=complete job/"$PREFIX-db-roles" --timeout=300s
kubectl -n "$NS" rollout status deployment/"$PREFIX-app" --timeout=300s
echo "deployed $TAG"
