# Two buckets: database backups (expire per variant) and app attachments.
# Encryption uses S3-managed keys (SSE-S3); a customer-managed KMS key would cost $1/month per key.

#trivy:ignore:AWS-0089 Access logging to another bucket is out of scope for the free tier.
resource "aws_s3_bucket" "backups" {
  bucket        = "${var.prefix}-backups"
  force_destroy = true
}

#trivy:ignore:AWS-0089 Access logging to another bucket is out of scope for the free tier.
resource "aws_s3_bucket" "files" {
  bucket        = "${var.prefix}-files"
  force_destroy = true
}

locals {
  buckets = {
    backups = aws_s3_bucket.backups.id
    files   = aws_s3_bucket.files.id
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  for_each                = local.buckets
  bucket                  = each.value
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

#trivy:ignore:AWS-0132 SSE-S3 instead of a paid customer-managed KMS key (cost); data is still encrypted at rest.
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  for_each = local.buckets
  bucket   = each.value
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "this" {
  for_each = local.buckets
  bucket   = each.value
  versioning_configuration {
    status = "Enabled"
  }
}

# Variant backup_retention_days: backups (and their old versions) expire automatically.
resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket = aws_s3_bucket.backups.id

  rule {
    id     = "expire-backups-after-${var.backup_retention_days}-days"
    status = "Enabled"
    filter {}

    expiration {
      days = var.backup_retention_days
    }
    noncurrent_version_expiration {
      noncurrent_days = 1
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}
