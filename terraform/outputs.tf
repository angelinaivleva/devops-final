output "public_ip" {
  description = "Elastic IP of the k3s node: the app URL is http://<ip>.sslip.io"
  value       = aws_eip.node.public_ip
}

output "app_url" {
  description = "App URL through Traefik ingress (sslip.io resolves to the IP)."
  value       = "http://${replace(aws_eip.node.public_ip, ".", "-")}.sslip.io"
}

output "instance_id" {
  description = "k3s node instance id (for SSM: aws ssm start-session --target <id>)."
  value       = aws_instance.k3s.id
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "vpc_cidr" {
  value = aws_vpc.main.cidr_block
}

output "subnets" {
  description = "Public and private subnet CIDRs."
  value = {
    public  = aws_subnet.public.cidr_block
    private = aws_subnet.private.cidr_block
  }
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "backup_bucket" {
  value = aws_s3_bucket.backups.id
}

output "files_bucket" {
  value = aws_s3_bucket.files.id
}

output "github_ci_role_arn" {
  description = "Put this in the GitHub repository variable AWS_ROLE_ARN."
  value       = aws_iam_role.github.arn
}

output "ssm_secret_path" {
  value = local.ssm_path
}
