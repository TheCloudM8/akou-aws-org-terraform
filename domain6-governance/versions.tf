terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.70"
      # works perfectly with 2025 services
    }
  }

  # Settings come from backend.hcl (see backend.hcl.example)
  backend "s3" {}
}
