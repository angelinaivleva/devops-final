# One-time bootstrap: the S3 bucket that holds the main stack's Terraform state.
# Its own state is local (terraform-bootstrap/terraform.tfstate, git-ignored).
terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "prefix" {
  type    = string
  default = "dv-angelina-ivleva-2696"
}

provider "aws" {
  region = "eu-central-1"
  default_tags {
    tags = { Project = var.prefix, ManagedBy = "terraform" }
  }
}

#trivy:ignore:AWS-0089 Access logging is out of scope for the free tier.
resource "aws_s3_bucket" "state" {
  bucket = "${var.prefix}-tfstate"
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

#trivy:ignore:AWS-0132 SSE-S3 instead of a paid customer-managed KMS key (cost); data is still encrypted at rest.
resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "state_bucket" {
  value = aws_s3_bucket.state.id
}
