variable "region" {
  type    = string
  default = "us-east-1"
}

variable "security_tooling_account_id" {
  description = "Output from 01-organization: security_tooling_account_id."
  type        = string
}

variable "org_admin_role_name" {
  type    = string
  default = "OrganizationAccountAccessRole"
}

variable "management_role_arn" {
  description = "Role to assume into the management account for delegated-admin registration calls. Leave empty (\"\") if you're already running as the management account."
  type        = string
  default     = ""
}

variable "aggregation_regions" {
  description = "Regions for Security Hub cross-region finding aggregation and Config aggregation, besides the home region."
  type        = list(string)
  default     = ["us-east-1", "us-west-2"]
}
variable "securityhub_ou_policies" {
  description = <<-EOT
    Per-OU Security Hub policy overrides, keyed by OU name exactly as it
    appears in Organizations. An OU listed here does NOT inherit the root
    policy — its policy fully replaces it.
  EOT
  type = map(object({
    service_enabled   = bool
    standards         = list(string) # "fsbp" and/or "cis"
    disabled_controls = list(string)
  }))
  default = {}
}