############################################
# 01-organization
#
# Run as the AWS Organizations *management* account. This is the only phase
# that ever runs there — everything after this (log archive, cloudtrail,
# security tooling, identity center) either assumes a role into a member
# account or runs as the delegated admin.
############################################

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # RESOURCE_CONTROL_POLICY and DECLARATIVE_POLICY_EC2 support landed in
      # relatively recent provider releases — pin high enough to have them.
      version = "~> 5.70"
    }
  }

  backend "s3" {
    key          = "01-organization/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    # bucket comes from backend.hcl (see backend.hcl.example)
  }
}

provider "aws" {
  region = var.region
}
