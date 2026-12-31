variable "region" {
  type    = string
  default = "us-east-1"
}

variable "log_archive_account_id" {
  description = "Account ID of the Log Archive account (output from 01-organization)."
  type        = string
}

variable "org_admin_role_name" {
  type    = string
  default = "OrganizationAccountAccessRole"
}

variable "organization_id" {
  description = "Org ID (o-xxxxxxxxxx), for the KMS key policy's aws:PrincipalOrgID grant."
  type        = string
}

variable "management_account_id" {
  description = "Management account ID, so its CloudTrail/admin roles can be trusted where needed."
  type        = string
}

variable "object_lock_mode" {
  description = "GOVERNANCE for a lab you intend to tear down; COMPLIANCE for true WORM (irreversible, cannot be shortened or bypassed by anyone, including root and AWS Support, until retention expires)."
  type        = string
  default     = "GOVERNANCE"
}

variable "object_lock_retention_days" {
  description = "Default retention period. Keep this small (e.g. 1) in GOVERNANCE-mode labs so teardown doesn't require waiting out retention."
  type        = number
  default     = 1
}

variable "security_tooling_analysis_role_arns" {
  description = "Specific role ARNs (not the account root) in the Security Tooling account that need read access to log archive data, e.g. Config/Security Hub delegated-admin roles."
  type        = list(string)
  default     = []
}
variable "org_trail_name" {
  description = "Name of the organization trail created in 03-cloudtrail. Used to scope CloudTrail's bucket and key grants to that exact trail."
  type        = string
  default     = "org-trail"
}