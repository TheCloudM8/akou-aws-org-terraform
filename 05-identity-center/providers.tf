############################################
# 05-identity-center
#
# IAM Identity Center must be enabled by hand in the management account
# console first (Terraform can't turn it on — there's no resource for the
# initial enablement, only for configuring it once it exists). This phase
# assumes that's already done and manages permission sets and assignments
# from there.
############################################

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    key          = "05-identity-center/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    # bucket comes from backend.hcl (see backend.hcl.example)
  }
}

provider "aws" {
  region = var.region

  dynamic "assume_role" {
    for_each = var.management_role_arn != "" ? [1] : []
    content {
      role_arn     = var.management_role_arn
      session_name = "terraform-identity-center"
    }
  }
}

data "aws_ssoadmin_instances" "this" {}
