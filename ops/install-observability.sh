#!/usr/bin/env bash
# Installs monitoring and logging: kube-prometheus-stack (Prometheus, Alertmanager, Grafana,
# node-exporter, kube-state-metrics), postgres-exporter, Loki and Alloy, plus the dashboard,
# alert rules and app ServiceMonitor from k8s/monitoring. Idempotent; run from the laptop.
#   ops/install-observability.sh
set -euo pipefail
source "$(dirname "$0")/lib.sh"
[[ $# -eq 0 ]] || { echo "usage: $0" >&2; exit 2; }
need kubectl helm
MON="$PREFIX-monitoring"
VALUES="$REPO_ROOT/monitoring"

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null
helm repo add grafana https://grafana.github.io/helm-charts >/dev/null
helm repo update prometheus-community grafana >/dev/null

# secrets first: Grafana and the exporter need them at start
kubectl apply -f "$REPO_ROOT/k8s/monitoring/namespace.yaml"
kubectl apply -f "$REPO_ROOT/k8s/monitoring/external-secrets.yaml"
kubectl -n "$MON" wait --for=condition=Ready externalsecret --all --timeout=120s

helm upgrade --install "$PREFIX-mon" prometheus-community/kube-prometheus-stack --version 96.2.1 \
  -n "$MON" -f "$VALUES/kube-prometheus-stack.yaml" --wait --timeout 10m
helm upgrade --install "$PREFIX-pg-exporter" prometheus-community/prometheus-postgres-exporter --version 8.4.0 \
  -n "$MON" -f "$VALUES/postgres-exporter.yaml" --wait
helm upgrade --install "$PREFIX-loki" grafana/loki --version 7.7.0 \
  -n "$MON" -f "$VALUES/loki.yaml" --wait --timeout 10m
helm upgrade --install "$PREFIX-alloy" grafana/alloy --version 1.16.1 \
  -n "$MON" -f "$VALUES/alloy.yaml" --wait

kubectl apply -k "$REPO_ROOT/k8s/monitoring"
kubectl -n "$MON" get pods
echo "Grafana: http://<node-ip>/grafana  (user admin, password: aws ssm get-parameter --with-decryption --name /$PREFIX/grafana-admin-password)"
