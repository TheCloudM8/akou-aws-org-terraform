############################################
# 04-security-tooling
#
# Two providers on purpose. Registering a delegated administrator is an
# Organizations-level action and can only be called *from the management
# account* — but once registered, the delegated admin account is what
# actually configures and administers the service day to day. Keeping
# day-to-day security ops out of the management account is the whole point
# of delegation, so almost everything below runs against `aws` (Security
# Tooling). Only the delegated-admin registrations, the Access Analyzer
# service-linked role and the organization lookups run against
# `aws.management`.
############################################

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.11"
    }
  }

  backend "s3" {
    key          = "04-security-tooling/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    # bucket comes from backend.hcl (see backend.hcl.example)
  }
}

provider "aws" {
  region = var.region

  assume_role {
    role_arn     = "arn:aws:iam::${var.security_tooling_account_id}:role/${var.org_admin_role_name}"
    session_name = "terraform-security-tooling"
  }
}

provider "aws" {
  alias  = "management"
  region = var.region

  # Leave management_role_arn empty if the credentials you're already
  # running Terraform with ARE the management account (e.g. an Identity
  # Center admin permission set). Set it if you need to assume into the
  # management account from somewhere else.
  dynamic "assume_role" {
    for_each = var.management_role_arn != "" ? [1] : []
    content {
      role_arn     = var.management_role_arn
      session_name = "terraform-delegate-admin"
    }
  }
}