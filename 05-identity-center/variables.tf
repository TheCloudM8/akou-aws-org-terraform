variable "region" {
  type    = string
  default = "us-east-1"
}

variable "management_role_arn" {
  description = "Role to assume into the management account. Leave empty if already running as management."
  type        = string
  default     = ""
}

variable "prod_account_id" {
  description = "Output from 01-organization: prod_account_id."
  type        = string
}

variable "dev_account_id" {
  description = "Output from 01-organization: dev_account_id."
  type        = string
}

variable "security_tooling_account_id" {
  description = "Output from 01-organization: security_tooling_account_id."
  type        = string
}

variable "session_duration" {
  description = "ISO-8601 duration for permission set sessions. Shorter sessions mean a disabled user's stale session runs out faster."
  type        = string
  default     = "PT4H"
}

variable "admins_group_name" {
  type    = string
  default = "Admins"
}

variable "developers_group_name" {
  type    = string
  default = "Developers"
}

variable "auditors_group_name" {
  type    = string
  default = "Auditors"
}
