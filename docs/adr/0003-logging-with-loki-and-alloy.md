# 0003. Central logging with Grafana Loki and Grafana Alloy

- Status: accepted
- Date: 2026-12-12

## Context
The variant requires `logging_stack: loki-alloy`. Logs from all pods must be searchable in one place,
one `request_id` must be traceable, and retention must be set.

## Decision
- **Loki** in single-binary mode with filesystem storage on a 5 Gi PVC, retention **7 days**
  (compactor retention enabled).
- **Alloy** as one Deployment using `loki.source.kubernetes` (logs through the Kubernetes API, no
  hostPath mounts). It adds `namespace`, `pod`, `container`, `app` labels and turns the JSON `level`
  into a label. `request_id` stays in the log line (high cardinality) and is filtered with
  `| json | request_id="..."`.
- Grafana (already part of kube-prometheus-stack) is the UI, with Loki as a provisioned datasource.

## Alternatives
- **Fluent Bit → CloudWatch Logs:** the other variant; costs per GB and is not this variant.
- **Loki with S3 storage:** more durable, but adds IAM and cost; logs are not critical data here.
- **Alloy as a DaemonSet tailing `/var/log/pods`:** more efficient at scale, needs hostPath; one node
  does not need it.

## Consequences
- Logs survive pod restarts but not the loss of the node's disk. Acceptable for this project.
- 7 days covers any incident during the project and the defence and fits the 30 GB disk.
