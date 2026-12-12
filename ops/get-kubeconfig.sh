#!/usr/bin/env bash
# Fetches the k3s kubeconfig from the node through SSM (no SSH) and writes ~/.kube/config
# pointing at the node's Elastic IP. Run from the laptop, in the repo root.
#   ops/get-kubeconfig.sh
set -euo pipefail
source "$(dirname "$0")/lib.sh"
[[ $# -eq 0 ]] || { echo "usage: $0" >&2; exit 2; }
need aws terraform jq

cd "$REPO_ROOT/terraform"
ID="$(terraform output -raw instance_id)"
IP="$(terraform output -raw public_ip)"

CMD_ID="$(aws ssm send-command --region "$REGION" --instance-ids "$ID" \
  --document-name AWS-RunShellScript --parameters 'commands=["cat /etc/rancher/k3s/k3s.yaml"]' \
  --query Command.CommandId --output text)"
for _ in $(seq 1 30); do
  STATUS="$(aws ssm get-command-invocation --region "$REGION" --command-id "$CMD_ID" --instance-id "$ID" \
    --query Status --output text 2>/dev/null || true)"
  [[ "$STATUS" == "Success" ]] && break
  [[ "$STATUS" == "Failed" ]] && die "could not read kubeconfig on the node (is k3s installed yet?)"
  sleep 2
done
[[ "${STATUS:-}" == "Success" ]] || die "timed out waiting for SSM"

mkdir -p ~/.kube
aws ssm get-command-invocation --region "$REGION" --command-id "$CMD_ID" --instance-id "$ID" \
  --query StandardOutputContent --output text | sed "s/127.0.0.1/$IP/" > ~/.kube/config
chmod 600 ~/.kube/config
echo "wrote ~/.kube/config for https://$IP:6443"
kubectl get nodes -o wide
