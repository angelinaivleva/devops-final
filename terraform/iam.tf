data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  ssm_path   = "/${var.prefix}"
}

# ---------- Node identity: instance profile, no keys on the VM ----------

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "node" {
  name               = "${var.prefix}-node-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

# Session Manager instead of SSH.
resource "aws_iam_role_policy_attachment" "node_ssm" {
  role       = aws_iam_role.node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

data "aws_iam_policy_document" "node" {
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"] # this action has no resource-level permissions
  }
  statement {
    sid       = "EcrPull"
    actions   = ["ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:BatchCheckLayerAvailability"]
    resources = [aws_ecr_repository.app.arn]
  }
  statement {
    sid       = "ReadOwnSecrets"
    actions   = ["ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath"]
    resources = ["arn:aws:ssm:${var.region}:${local.account_id}:parameter${local.ssm_path}/*"]
  }
  statement {
    sid       = "DecryptSecrets"
    actions   = ["kms:Decrypt"]
    resources = ["arn:aws:kms:${var.region}:${local.account_id}:alias/aws/ssm"]
  }
  statement {
    sid       = "Buckets"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.backups.arn, aws_s3_bucket.files.arn]
  }
  statement {
    sid       = "BucketObjects"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.backups.arn}/*", "${aws_s3_bucket.files.arn}/*"]
  }
}

#trivy:ignore:AWS-0057 ecr:GetAuthorizationToken only supports Resource "*"; all other statements are scoped.
resource "aws_iam_role_policy" "node" {
  name   = "${var.prefix}-node-policy"
  role   = aws_iam_role.node.id
  policy = data.aws_iam_policy_document.node.json
}

resource "aws_iam_instance_profile" "node" {
  name = "${var.prefix}-node-profile"
  role = aws_iam_role.node.name
}

# ---------- CI identity: GitHub Actions OIDC, no long-lived keys ----------

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "github_assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    # Only main, tags and the deployment environments of this repo may deploy.
    # GitHub's sub claim is "repo:owner@owner_id/repo@repo_id:..." (newer format, matched by ID)
    # or "repo:owner/repo:..." (older format); both are accepted, nothing else.
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = flatten([
        for r in [var.github_repository_ids, var.github_repository] : [
          "repo:${r}:ref:refs/heads/main",
          "repo:${r}:ref:refs/tags/v*",
          "repo:${r}:environment:staging",
          "repo:${r}:environment:prod",
        ]
      ])
    }
  }
}

resource "aws_iam_role" "github" {
  name               = "${var.prefix}-github-ci"
  assume_role_policy = data.aws_iam_policy_document.github_assume.json
}

data "aws_iam_policy_document" "github" {
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }
  statement {
    sid = "EcrPush"
    actions = [
      "ecr:BatchCheckLayerAvailability", "ecr:BatchGetImage", "ecr:CompleteLayerUpload",
      "ecr:DescribeImages", "ecr:GetDownloadUrlForLayer", "ecr:InitiateLayerUpload",
      "ecr:PutImage", "ecr:UploadLayerPart",
    ]
    resources = [aws_ecr_repository.app.arn]
  }
  # Deploys run kubectl on the node through SSM Run Command: no open Kubernetes API for CI.
  statement {
    sid     = "DeployViaSsm"
    actions = ["ssm:SendCommand"]
    resources = [
      aws_instance.k3s.arn,
      "arn:aws:ssm:${var.region}::document/AWS-RunShellScript",
    ]
  }
  statement {
    sid       = "ReadCommandResult"
    actions   = ["ssm:GetCommandInvocation", "ssm:ListCommandInvocations"]
    resources = ["*"] # these actions have no resource-level permissions
  }
}

#trivy:ignore:AWS-0057 GetAuthorizationToken and GetCommandInvocation only support Resource "*"; push and SendCommand are scoped.
resource "aws_iam_role_policy" "github" {
  name   = "${var.prefix}-github-ci-policy"
  role   = aws_iam_role.github.id
  policy = data.aws_iam_policy_document.github.json
}
