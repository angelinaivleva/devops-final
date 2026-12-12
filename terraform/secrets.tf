# Secret PLACEHOLDERS in SSM Parameter Store (SecureString, free standard tier).
# Terraform creates them with a dummy value and never touches the value again;
# real values are set outside Terraform: see ops/set-secrets.sh.
locals {
  secret_names = [
    "secret-key", # app SECRET_KEY
    "postgres-admin-password",
    "db-app-rw-password", # app connects as app_rw
    "db-app-ro-password", # Grafana / reporting
    "grafana-admin-password",
  ]
}

resource "aws_ssm_parameter" "secret" {
  for_each    = toset(local.secret_names)
  name        = "${local.ssm_path}/${each.key}"
  description = "Managed outside Terraform; value set by ops/set-secrets.sh"
  type        = "SecureString"
  value       = "CHANGE_ME"

  lifecycle {
    ignore_changes = [value]
  }
}
