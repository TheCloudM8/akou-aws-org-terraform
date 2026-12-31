############################################
# KMS CMK for all log archive data
#
# The key policy is the root of authorization for KMS — an IAM policy alone
# grants nothing unless the key policy delegates to the account/principal
# in the first place. Every grant below exists for a specific reason;
# there's no blanket "authorized users" list.
############################################

data "aws_caller_identity" "current" {}

resource "aws_kms_key" "log_archive" {
  description             = "CMK for org CloudTrail, Config, and other log archive data."
  deletion_window_in_days = 30
  enable_key_rotation     = true # symmetric only — irrelevant here since this is a standard AWS_KMS-origin symmetric key

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Without this, you can lock yourself out of the key entirely —
        # IAM policies in this account can only grant what the key policy
        # first delegates to the account.
        Sid       = "EnableAccountRootPermissions"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        # aws:SourceArn scopes this to trails that actually belong to your
        # org's management account, rather than trusting the CloudTrail
        # service principal unconditionally — otherwise this is the classic
        # confused-deputy setup (a similarly-trusted trail in someone
        # else's account could be pointed at your key).
        Sid       = "AllowOrgCloudTrailToEncryptLogs"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action = ["kms:GenerateDataKey*",
        "kms:Decrypt"]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:SourceArn" = "arn:aws:cloudtrail:${var.region}:${var.management_account_id}:trail/${var.org_trail_name}"
          }
        }
      },
      {
        Sid       = "AllowCloudTrailToDescribeKey"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "kms:DescribeKey"
        Resource  = "*"
        Condition = {
          StringEquals = {
            "aws:SourceArn" = "arn:aws:cloudtrail:${var.region}:${var.management_account_id}:trail/${var.org_trail_name}"
          }
        }
      },
      {
        # Org-scoped read without enumerating every account ID. This is
        # what lets Config, Security Hub, and delegated-admin tooling in
        # *any* member account decrypt log data without a per-account grant.
        Sid       = "AllowOrgDecryptForReadOnlyAnalysis"
        Effect    = "Allow"
        Principal = "*"
        Action    = ["kms:Decrypt", "kms:DescribeKey"]
        Resource  = "*"
        Condition = {
          StringEquals = {
            "aws:PrincipalOrgID" = var.organization_id
          }
        }
      }
    ]
  })
}

resource "aws_kms_alias" "log_archive" {
  name          = "alias/log-archive"
  target_key_id = aws_kms_key.log_archive.key_id
}

############################################
# Log archive S3 bucket
#
# Object Lock is a one-way door: it can be enabled on a new or an existing
# bucket, but once it is on you can't turn it off or suspend versioning.
# It is enabled at creation here so every log is covered. GOVERNANCE mode
# with a short retention is the default here specifically so this lab can
# be torn down; COMPLIANCE mode is the correct exam answer for true WORM,
# and it means nobody — not root, not AWS Support — can delete an object
# before its retention expires.
############################################

resource "random_id" "log_bucket_suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "log_archive" {
  bucket = "org-log-archive-${random_id.log_bucket_suffix.hex}"

  object_lock_enabled = true

  lifecycle {
    prevent_destroy = true
  }
}

# Object Lock requires versioning — this isn't optional.
resource "aws_s3_bucket_versioning" "log_archive" {
  bucket = aws_s3_bucket.log_archive.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "log_archive" {
  bucket = aws_s3_bucket.log_archive.id

  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.object_lock_retention_days
    }
  }

  depends_on = [aws_s3_bucket_versioning.log_archive]
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_archive" {
  bucket = aws_s3_bucket.log_archive.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.log_archive.arn
    }
    # Cuts KMS request volume (and cost) roughly 99% on high-PUT-volume log
    # buckets, at no loss of protection — still the same CMK underneath.
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "log_archive" {
  bucket = aws_s3_bucket.log_archive.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "log_archive" {
  bucket = aws_s3_bucket.log_archive.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat([
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.log_archive.arn,
          "${aws_s3_bucket.log_archive.arn}/*",
        ]
        Condition = {
          Bool = { "aws:SecureTransport" = "false" }
        }
      },
      {
        Sid       = "AllowCloudTrailWrite"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.log_archive.arn}/AWSLogs/${var.organization_id}/*"
        Condition = {
          StringEquals = {
            "s3:x-amz-acl"  = "bucket-owner-full-control"
            "aws:SourceArn" = "arn:aws:cloudtrail:${var.region}:${var.management_account_id}:trail/${var.org_trail_name}"
          }
        }
        }, {
        Sid       = "AllowCloudTrailWriteManagementAccount"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.log_archive.arn}/AWSLogs/${var.management_account_id}/*"
        Condition = {
          StringEquals = {
            "s3:x-amz-acl"  = "bucket-owner-full-control"
            "aws:SourceArn" = "arn:aws:cloudtrail:${var.region}:${var.management_account_id}:trail/${var.org_trail_name}"
          }
        }
      },
      {
        Sid       = "AllowCloudTrailGetBucketAcl"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:GetBucketAcl"
        Resource  = aws_s3_bucket.log_archive.arn
        Condition = {
          StringEquals = {
            "aws:SourceArn" = "arn:aws:cloudtrail:${var.region}:${var.management_account_id}:trail/${var.org_trail_name}"
          }
        }
      }
      ], length(var.security_tooling_analysis_role_arns) == 0 ? [] : [
      {
        # Left out when no roles are given: S3 rejects an empty principal.
        #
        # Scoped to specific role ARNs, not the account root — granting to
        # `:root` delegates to the *entire* account, meaning that account's
        # own admins could hand read access to anyone. Naming the actual
        # security-tooling roles keeps this to the principals that need it.
        Sid    = "AllowSecurityToolingReadForAnalysis"
        Effect = "Allow"
        Principal = {
          AWS = var.security_tooling_analysis_role_arns
        }
        Action = [
          "s3:GetObject",
          "s3:ListBucket",
        ]
        Resource = [
          aws_s3_bucket.log_archive.arn,
          "${aws_s3_bucket.log_archive.arn}/*",
        ]
      }
    ])
  })
}
