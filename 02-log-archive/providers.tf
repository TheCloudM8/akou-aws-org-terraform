############################################
# 02-log-archive
#
# Runs as the Log Archive account. Whoever applies this needs credentials
# that can assume the org-created access role into that account (typically
# an admin in the management account, or an Identity Center permission set
# with that trust already in place).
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

  backend "s3" {
    key          = "02-log-archive/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    # bucket comes from backend.hcl (see backend.hcl.example)
  }
}

provider "aws" {
  region = var.region

  assume_role {
    role_arn     = "arn:aws:iam::${var.log_archive_account_id}:role/${var.org_admin_role_name}"
    session_name = "terraform-log-archive"
  }
}
