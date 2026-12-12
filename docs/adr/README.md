# Architecture decision records

| # | Decision |
|---|---|
| [0001](0001-k3s-on-a-single-ec2-node.md) | k3s on a single EC2 node |
| [0002](0002-secrets-from-ssm-via-external-secrets.md) | Secrets in SSM Parameter Store, delivered by External Secrets Operator |
| [0003](0003-logging-with-loki-and-alloy.md) | Central logging with Grafana Loki and Grafana Alloy |
| [0004](0004-backups-to-s3-with-lifecycle.md) | Nightly pg_dump to S3 with a 30-day lifecycle |
| [0005](0005-deploy-through-ssm-run-command.md) | CI deploys through SSM Run Command, authenticated by GitHub OIDC |
