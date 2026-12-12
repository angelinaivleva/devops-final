# Changelog

All notable changes to this project are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- CI security gates: gitleaks (full history), Trivy image scan (fails on HIGH/CRITICAL),
  pip-audit, Trivy IaC config scan and a password-policy check against the variant.
- `ops/check-password-policy.sh`.
- Variant table and "Thesis topics" theme in the README.
- `CHANGELOG.md`.

### Changed
- Default `APP_NAME` is now "Thesis Topics".
