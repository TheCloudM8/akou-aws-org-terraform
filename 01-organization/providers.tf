############################################
# 01-organization
#
# Run as the AWS Organizations *management* account. 03-cloudtrail and
# 05-identity-center also run there. 02-log-archive and 04-security-tooling
# assume a role into their member accounts, and 04 also makes its
# delegated-admin registration calls in the management account.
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
