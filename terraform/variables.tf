variable "prefix" {
  description = "Variant resource_prefix: the start of every resource name."
  type        = string
  default     = "dv-angelina-ivleva-2696"
}

variable "region" {
  description = "AWS region for everything."
  type        = string
  default     = "eu-central-1"
}

variable "vpc_cidr" {
  description = "Variant vpc_cidr."
  type        = string
  default     = "10.70.0.0/16"
}

variable "public_subnet_cidr" {
  description = "Public subnet: the k3s node with the ingress."
  type        = string
  default     = "10.70.1.0/24"
}

variable "private_subnet_cidr" {
  description = "Private subnet: no route to the internet; for internal-only resources."
  type        = string
  default     = "10.70.2.0/24"
}

variable "instance_type" {
  description = "k3s server VM. k3s + PostgreSQL + Prometheus/Grafana/Loki need more than 4 GB RAM (4 GB ran out of memory)."
  type        = string
  default     = "m7i-flex.large"
}

variable "root_volume_gb" {
  description = "Root disk size of the k3s VM (GB)."
  type        = number
  default     = 30
}

variable "admin_cidr" {
  description = "Your public IP as x.x.x.x/32. Only this address may reach the Kubernetes API (6443). There is no SSH: use SSM Session Manager."
  type        = string
}

variable "github_repository" {
  description = "owner/name of the GitHub repo allowed to assume the CI role through OIDC."
  type        = string
  default     = "angelinaivleva/dv-angelina-ivleva-2696-campus-platform"
}

variable "github_repository_ids" {
  description = "owner@owner_id/repo@repo_id as GitHub now writes it in the OIDC sub claim (IDs survive renames)."
  type        = string
  default     = "angelinaivleva@239139820/dv-angelina-ivleva-2696-campus-platform@1493984810"
}

variable "backup_retention_days" {
  description = "Variant backup_retention_days: backups expire after this many days."
  type        = number
  default     = 30
}
