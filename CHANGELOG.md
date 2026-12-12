# Changelog

All notable changes to this project are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- Terraform for AWS: VPC 10.70.0.0/16 with public/private subnets, k3s VM bootstrapped by
  cloud-init, ECR, S3 buckets with 30-day backup expiry, SSM secret placeholders, GitHub OIDC role.
- `ops/set-secrets.sh` to set and rotate secrets in SSM Parameter Store.
- CI security gates: gitleaks (full history), Trivy image scan (fails on HIGH/CRITICAL),
  pip-audit, Trivy IaC config scan and a password-policy check against the variant.
- `ops/check-password-policy.sh`.
- Variant table and "Thesis topics" theme in the README.
- `CHANGELOG.md`.

### Changed
- Default `APP_NAME` is now "Thesis Topics".
