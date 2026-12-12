# 0001. k3s on a single EC2 node

- Status: accepted
- Date: 2026-12-12

## Context
The variant requires `cluster: k3s-1-node`. The project runs on a new AWS account on the Free plan
($100–200 credits). EKS costs $0.10/h for the control plane alone, and the stack (app, PostgreSQL,
Prometheus, Grafana, Loki, Alloy, External Secrets) needs about 4 GB of RAM under load.

## Decision
Run k3s on one `m7i-flex.large` (2 vCPU, 8 GB, free-tier eligible type) in the public subnet with an
Elastic IP, provisioned by Terraform and bootstrapped by cloud-init. Use the bundled Traefik ingress
and `local-path` storage. The node is stopped when not in use.

## Alternatives
- **EKS:** managed control plane, but ~$73/month before any node; not in the variant.
- **2 × t3.small (k3s server + agent):** a real multi-node drill, but 2 GB per node is too tight for
  the monitoring stack, and it is not this variant.
- **`c7i-flex.large` (4 GB):** the first choice, but the node ran out of memory once
  Prometheus, Grafana, Loki and Alloy were installed (Grafana OOM-killed, API server unresponsive).
  Moved to `m7i-flex.large` with an in-place `terraform apply`; it now uses about 4 GB of 8 GB.
- **kind/k3d on a laptop:** free, but the rubric caps orchestration at half points.

## Consequences
- No high availability: a node failure stops everything. Accepted for a course project; the
  Deployment still runs 2 replicas so rolling updates have zero downtime.
- One public IP serves the app and Grafana through Traefik; no paid load balancer.
- Everything is recreated by `terraform apply` + scripts, which is tested by destroy and apply.
