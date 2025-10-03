terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws    = { source = "hashicorp/aws", version = "~> 5.0" }
    random = { source = "hashicorp/random" }
  }
}

provider "aws" {
  region = var.aws_region
}

resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

# ---------- Simple resource to scope Dev permissions ----------
resource "aws_s3_bucket" "app" {
  bucket = "${var.project_name}-app-bucket-${random_string.suffix.result}"
  tags   = { Project = var.project_name }
}

# ---------- IAM Groups ----------
resource "aws_iam_group" "developers" { name = "${var.project_name}-developers" }
resource "aws_iam_group" "auditors" { name = "${var.project_name}-auditors" }
resource "aws_iam_group" "limited_admins" { name = "${var.project_name}-limited-admins" }

# ---------- Policies (files) ----------
data "aws_iam_policy_document" "bad_wildcard" {
  statement {
    effect    = "Allow"
    actions   = ["*"]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "bad_wildcard" {
  name        = "${var.project_name}-BAD-wildcard-admin"
  description = "Demonstration only: DO NOT ATTACH. Shows why *:* is dangerous."
  policy      = data.aws_iam_policy_document.bad_wildcard.json
}

# Developer policy: scoped S3 access to this repo's bucket, read CloudWatch Logs
data "aws_iam_policy_document" "dev" {
  statement {
    sid       = "S3BucketList"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.app.arn]
  }
  statement {
    sid       = "S3ObjectRW"
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.app.arn}/*"]
  }
  statement {
    sid    = "CloudWatchLogsRead"
    effect = "Allow"
    actions = [
      "logs:DescribeLogGroups", "logs:DescribeLogStreams", "logs:GetLogEvents", "logs:FilterLogEvents"
    ]
    resources = ["*"]
  }
  statement {
    sid       = "DenyIAM"
    effect    = "Deny"
    actions   = ["iam:*"]
    resources = ["*"]
  }
  statement {
    sid       = "DenyBilling"
    effect    = "Deny"
    actions   = ["aws-portal:*", "account:*", "organizations:*", "ce:*", "cur:*", "billing:*"]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "dev" {
  name   = "${var.project_name}-dev-policy"
  policy = data.aws_iam_policy_document.dev.json
}

# Limited Admin ALLOW: manage compute/db but not IAM/Billing
data "aws_iam_policy_document" "limited_admin_allow" {
  statement {
    effect = "Allow"
    actions = [
      "ec2:*",
      "rds:*",
      "elasticloadbalancing:*",
      "autoscaling:*",
      "cloudwatch:*",
      "logs:*"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "limited_admin_allow" {
  name   = "${var.project_name}-limited-admin-allow"
  policy = data.aws_iam_policy_document.limited_admin_allow.json
}

# Limited Admin DENY guardrails: no IAM, no CloudTrail stop/delete, no billing
data "aws_iam_policy_document" "limited_admin_deny" {
  statement {
    effect    = "Deny"
    actions   = ["iam:*"]
    resources = ["*"]
  }
  statement {
    effect = "Deny"
    actions = [
      "cloudtrail:DeleteTrail",
      "cloudtrail:StopLogging",
      "cloudtrail:UpdateTrail",
      "cloudtrail:PutEventSelectors"
    ]
    resources = ["*"]
  }
  statement {
    effect    = "Deny"
    actions   = ["aws-portal:*", "account:*", "organizations:*", "ce:*", "cur:*", "billing:*"]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "limited_admin_deny" {
  name   = "${var.project_name}-limited-admin-deny-guardrails"
  policy = data.aws_iam_policy_document.limited_admin_deny.json
}

# Attach policies to groups
resource "aws_iam_group_policy_attachment" "dev_attach" {
  group      = aws_iam_group.developers.name
  policy_arn = aws_iam_policy.dev.arn
}

# Auditor uses AWS managed SecurityAudit for broad read-only security visibility
resource "aws_iam_group_policy_attachment" "auditor_attach_sec" {
  group      = aws_iam_group.auditors.name
  policy_arn = "arn:aws:iam::aws:policy/SecurityAudit"
}

resource "aws_iam_group_policy_attachment" "limadmin_allow_attach" {
  group      = aws_iam_group.limited_admins.name
  policy_arn = aws_iam_policy.limited_admin_allow.arn
}

resource "aws_iam_group_policy_attachment" "limadmin_deny_attach" {
  group      = aws_iam_group.limited_admins.name
  policy_arn = aws_iam_policy.limited_admin_deny.arn
}

# ---------- IAM Users for testing (no passwords; create access keys manually) ----------
resource "aws_iam_user" "dev_user" { name = "dev_user" }
resource "aws_iam_user" "auditor_user" { name = "auditor_user" }
resource "aws_iam_user" "limited_admin_user" { name = "limited_admin_user" }

# Group memberships
resource "aws_iam_user_group_membership" "dev_group_mem" {
  user   = aws_iam_user.dev_user.name
  groups = [aws_iam_group.developers.name]
}
resource "aws_iam_user_group_membership" "auditor_group_mem" {
  user   = aws_iam_user.auditor_user.name
  groups = [aws_iam_group.auditors.name]
}
resource "aws_iam_user_group_membership" "limadmin_group_mem" {
  user   = aws_iam_user.limited_admin_user.name
  groups = [aws_iam_group.limited_admins.name]
}

# Tip: For real use, enforce MFA etc. For this lab, keys are created manually in console.
