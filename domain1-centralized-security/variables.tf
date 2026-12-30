variable "security_account_id" {
  description = "Account ID of the delegated security administrator account"
  type        = string
}

variable "log_source_account_ids" {
  description = "Account IDs that Security Lake collects logs from"
  type        = list(string)
}
