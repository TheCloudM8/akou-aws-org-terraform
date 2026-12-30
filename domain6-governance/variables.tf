variable "member_accounts" {
  description = "Member accounts to create. Must include logging, security, dev and prod; each email must be unique across AWS."
  type = list(object({
    name  = string
    email = string
  }))
}
