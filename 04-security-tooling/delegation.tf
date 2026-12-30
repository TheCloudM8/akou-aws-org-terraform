############################################
# Delegated administrator registration
#
# Called against the management account. This is what keeps day-to-day
# security operations out of the management account going forward — after
# this runs once, the Security Tooling account administers each of these
# services org-wide.
############################################

resource "aws_guardduty_organization_admin_account" "this" {
  provider         = aws.management
  admin_account_id = var.security_tooling_account_id
}

resource "aws_securityhub_organization_admin_account" "this" {
  provider         = aws.management
  admin_account_id = var.security_tooling_account_id
}

resource "aws_organizations_delegated_administrator" "config" {
  provider          = aws.management
  account_id        = var.security_tooling_account_id
  service_principal = "config.amazonaws.com"
}

# Config gates its two org-level APIs behind two DIFFERENT service principals.
# The registration above (config.amazonaws.com) only unlocks
# PutConfigurationAggregator. Organization Config rules and organization
# conformance packs are gated separately, and without this second
# registration every aws_config_organization_managed_rule fails with
# OrganizationAccessDeniedException. See the header comment in config.tf.
resource "aws_organizations_delegated_administrator" "config_multiaccount" {
  provider          = aws.management
  account_id        = var.security_tooling_account_id
  service_principal = "config-multiaccountsetup.amazonaws.com"
}

resource "aws_organizations_delegated_administrator" "access_analyzer" {
  provider          = aws.management
  account_id        = var.security_tooling_account_id
  service_principal = "access-analyzer.amazonaws.com"
}
