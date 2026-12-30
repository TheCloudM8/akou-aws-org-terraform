output "organization_id" {
  value = aws_organizations_organization.this.id
}

output "root_id" {
  value = aws_organizations_organization.this.roots[0].id
}

output "security_ou_id" {
  value = aws_organizations_organizational_unit.security.id
}

output "log_archive_ou_id" {
  value = aws_organizations_organizational_unit.log_archive_ou.id
}

output "security_tooling_ou_id" {
  value = aws_organizations_organizational_unit.security_tooling_ou.id
}

output "workloads_ou_id" {
  value = aws_organizations_organizational_unit.workloads.id
}

output "prod_ou_id" {
  value = aws_organizations_organizational_unit.prod_ou.id
}

output "dev_ou_id" {
  value = aws_organizations_organizational_unit.dev_ou.id
}

output "suspended_ou_id" {
  value = aws_organizations_organizational_unit.suspended.id
}

output "log_archive_account_id" {
  value = aws_organizations_account.log_archive.id
}

output "security_tooling_account_id" {
  value = aws_organizations_account.security_tooling.id
}

output "prod_account_id" {
  value = aws_organizations_account.prod.id
}

output "dev_account_id" {
  value = aws_organizations_account.dev.id
}
