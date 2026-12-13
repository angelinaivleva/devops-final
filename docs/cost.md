# Cost estimate and teardown

Region `eu-central-1`. Paid from the AWS Free plan credits.

| Resource | Size | Billing | Notes |
|---|---|---|---|
| EC2 `m7i-flex.large` (8 GB) | 1 node | per hour while running | stopped when not working |
| EBS gp3 | 30 GB | per GB-month | encrypted root disk |
| Public IPv4 (Elastic IP) | 1 | per hour, also while the node is stopped | |
| S3 | backups, attachments, state | per GB-month | backups expire after 30 days |
| ECR | < 500 MB | free tier | lifecycle keeps 20 images + releases |
| SSM Parameter Store | 5 standard parameters | free | |
| NAT gateway, load balancer, EKS | none | — | avoided on purpose |

Monthly estimate ([AWS Pricing Calculator](https://calculator.aws/#/estimate?id=f57c96faba1441d0885594fedb0469fac3560086)): **90.38 USD/month** if the node runs 24/7 (EC2 m7i-flex.large + 30 GB gp3 86.60, public IPv4 3.65, S3 0.03, ECR 0.10). Stopping the node when not in use cuts the instance part in proportion; disk and IPv4 are still billed.

## Teardown

At the end of the course:

```bash
cd terraform && terraform destroy
cd ../terraform-bootstrap && terraform destroy   # after the main state is gone
```

Then check for leftovers: EC2 → Volumes / Snapshots / Elastic IPs, ECR, S3, in `eu-central-1`.
