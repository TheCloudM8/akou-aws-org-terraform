variable "region" {
  description = "Home region for the management account provider."
  type        = string
  default     = "us-east-1"
}

variable "log_archive_email" {
  description = "Root email for the Log Archive account. Use plus-addressing: aws+logarchive@example.com."
  type        = string
}

variable "security_tooling_email" {
  description = "Root email for the Security Tooling account."
  type        = string
}

variable "prod_email" {
  description = "Root email for the Prod workload account."
  type        = string
}

variable "dev_email" {
  description = "Root email for the Dev workload account."
  type        = string
}

variable "org_admin_role_name" {
  description = "IAM role name Organizations creates in every new member account for the management account to assume."
  type        = string
  default     = "OrganizationAccountAccessRole"
}
