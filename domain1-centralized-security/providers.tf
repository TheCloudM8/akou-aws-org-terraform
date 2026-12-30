terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.70"
    }
  }
  # Settings come from backend.hcl (see backend.hcl.example)
  backend "s3" {}
}

provider "aws" {
  region = "us-east-1"
}
