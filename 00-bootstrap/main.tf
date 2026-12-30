############################################
# 00-bootstrap
#
# Creates the S3 bucket that every later phase uses as its remote state
# backend. This phase intentionally uses *local* state — you cannot point a
# backend at a bucket that doesn't exist yet, so this one bucket is the one
# piece of state we accept keeping on disk. After the first apply, note the
# `backend_bucket` output and never destroy this phase without first
# confirming nothing else still points at it.
#
# State locking: Terraform >= 1.10 supports native S3 locking
# (`use_lockfile = true` in the backend block), so no separate DynamoDB
# lock table is required here. If you're on an older Terraform version,
# add a DynamoDB table + `dynamodb_table` argument to each backend block
# instead.
############################################

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region = var.region
}

# Random suffix so the bucket name is globally unique without you having to
# hand-pick one.
resource "random_id" "backend_suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "backend" {
  bucket = "${var.backend_bucket_prefix}-${random_id.backend_suffix.hex}"

  # Terraform state can contain secrets (e.g. temporary credentials in
  # provider debug output that leaked into state). Never let this bucket be
  # destroyed by an errant `terraform destroy` on this phase.
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "backend" {
  bucket = aws_s3_bucket.backend.id
  versioning_configuration {
    status = "Enabled" # state file history = your rollback path if state corrupts
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "backend" {
  bucket = aws_s3_bucket.backend.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "backend" {
  bucket = aws_s3_bucket.backend.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Belt-and-suspenders: even if someone loosens the bucket policy later, deny
# non-TLS access to state (which can contain sensitive values).
resource "aws_s3_bucket_policy" "backend_tls_only" {
  bucket = aws_s3_bucket.backend.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.backend.arn,
          "${aws_s3_bucket.backend.arn}/*",
        ]
        Condition = {
          Bool = { "aws:SecureTransport" = "false" }
        }
      }
    ]
  })
}
