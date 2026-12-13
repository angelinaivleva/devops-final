# Changelog

All notable changes to this project are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- `docs/cost.md`: AWS Pricing Calculator estimate (90.38 USD/month at 24/7) with the shared link.
- README: demo video link; live URLs marked offline after teardown.

## [1.0.0] - 2026-12-12

First stable release of the platform: all variant requirements, gates, CD with prod approval,
monitoring, logging, backups and drills in place.

### Added
- `ops/collect-evidence.sh`: read-only dump of cluster, registry, network, DB policy, secret
  metadata (no values), backups and identity, for audits and the project report.

## [0.2.0] - 2026-12-12

### Security
- Pin `requests==2.34.2` (transitive via google-cloud-storage). The first attempt pinned 2.31.0 and
  was blocked by the required `dependency-audit (pip-audit)` gate (3 advisories).

### Fixed
- `CampusDatabaseDown` now also fires when `pg_up` is missing: with PostgreSQL stopped the exporter
  and the app stop reporting, so the alert never fired in the alert drill (only `CampusAppDown` did).
- README: the secret rotation steps include re-running the `db-roles` Job and restarting the app.

## [0.1.0] - 2026-12-12

### Added
- README: architecture diagram, deploy from zero, CI/CD, rollback, operations, troubleshooting;
  variant table links to the files that apply each value.
- ADRs 0001–0005 in `docs/adr/`, cost and teardown notes in `docs/cost.md`.
- Monitoring: kube-prometheus-stack (Prometheus 7-day retention, Alertmanager, Grafana at `/grafana`),
  postgres-exporter as `app_ro`, app ServiceMonitor, alert rules (5xx > 2 %, p95 > 400 ms, app down,
  restarts, DB down, disk), dashboard JSON in `k8s/monitoring/dashboards/`.
- Logging: Grafana Loki (7-day retention) + Grafana Alloy shipping all pod logs.
- CD: merge to main builds, pushes `<git-sha>` to ECR and deploys it; tag `vX.Y.Z` adds the semver
  tag, creates a GitHub Release and deploys to `prod` after approval; one-click `rollback` workflow.
  AWS access via GitHub OIDC, deploys via SSM Run Command.
- Kubernetes manifests (Kustomize): app Deployment (2 replicas, probes, limits), Service, Traefik
  Ingress, HPA at 60 % CPU, PDB; PostgreSQL 18 StatefulSet with PVC and passwordcheck (min 12);
  roles admin / app_rw / app_ro; External Secrets from SSM; nightly backup CronJob (02:11 UTC) to S3.
- Ops scripts: deploy, get-kubeconfig, cluster-bootstrap, backup, restore, healthcheck.
- Terraform for AWS: VPC 10.70.0.0/16 with public/private subnets, k3s VM bootstrapped by
  cloud-init, ECR, S3 buckets with 30-day backup expiry, SSM secret placeholders, GitHub OIDC role.
- `ops/set-secrets.sh` to set and rotate secrets in SSM Parameter Store.
- CI security gates: gitleaks (full history), Trivy image scan (fails on HIGH/CRITICAL),
  pip-audit, Trivy IaC config scan and a password-policy check against the variant.
- `ops/check-password-policy.sh`.
- Variant table and "Thesis topics" theme in the README.
- `CHANGELOG.md`.

### Fixed
- k3s node moved from `c7i-flex.large` (4 GB) to `m7i-flex.large` (8 GB): with monitoring and logging installed the node ran out of memory and the API stopped answering.
- Grafana memory limit raised to 600 Mi; 256 Mi got it OOM-killed (exit 137) and broke the UI.
- CD deploy step runs under /bin/sh on the node: no `pipefail` in the SSM script (#13).
- GitHub OIDC trust policy accepts the ID-based `sub` claim (`owner@id/repo@id`), so CD can assume its AWS role (#11).

### Changed
- Default `APP_NAME` is now "Thesis Topics".

[Unreleased]: https://github.com/angelinaivleva/dv-angelina-ivleva-2696-campus-platform/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/angelinaivleva/dv-angelina-ivleva-2696-campus-platform/compare/v0.2.0...v1.0.0
[0.2.0]: https://github.com/angelinaivleva/dv-angelina-ivleva-2696-campus-platform/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/angelinaivleva/dv-angelina-ivleva-2696-campus-platform/releases/tag/v0.1.0
