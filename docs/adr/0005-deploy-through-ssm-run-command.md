# 0005. CI deploys through SSM Run Command, authenticated by GitHub OIDC

- Status: accepted
- Date: 2026-12-12

## Context
GitHub-hosted runners must deploy to the cluster without long-lived AWS keys, and without exposing
the Kubernetes API to the internet (it is open only to the admin IP).

## Decision
- GitHub Actions assumes an IAM role through **OIDC**. The trust policy accepts only this repository
  (by owner/repo ID and by name), branch `main`, tags `v*` and environments `staging`/`prod`.
- The role can push to the one ECR repository and run `ssm:SendCommand` with `AWS-RunShellScript` on
  the one instance. The deploy step sends a command that fetches the exact commit and runs
  `ops/deploy.sh <tag>` on the node with the node's own kubeconfig.
- Releases deploy through the `prod` environment, which requires a reviewer's approval.

## Alternatives
- **Open 6443 to GitHub's IP ranges:** thousands of CIDRs, changing; a large attack surface.
- **Self-hosted runner on the node:** simple, but runs arbitrary workflow code on the production node.
- **Argo CD (GitOps pull):** good practice, but another component on a single 8 GB node.

## Consequences
- No inbound access is needed for CI; every deploy is logged in SSM and CloudTrail.
- Deploys depend on the SSM agent being online; `ops/deploy.sh` can also be run by hand.
