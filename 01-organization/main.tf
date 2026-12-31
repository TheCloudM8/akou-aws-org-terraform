############################################
# Organization, OUs, and member accounts
#
# If you already have an organization, don't apply this blind — import it
# first, or Terraform will try (and fail) to create one that already exists:
#   terraform import aws_organizations_organization.this o-xxxxxxxxxx
############################################

resource "aws_organizations_organization" "this" {
  feature_set = "ALL" # required for SCPs, RCPs, tag policies, declarative policies

  enabled_policy_types = [
    "SERVICE_CONTROL_POLICY",
    "RESOURCE_CONTROL_POLICY", # ceiling on your *resources*, regardless of caller
    "TAG_POLICY",
    "DECLARATIVE_POLICY_EC2", # desired-state EC2 config, not an API deny
  ]

  # Every account below needs to be able to send API calls that Organizations
  # itself uses to administer them (e.g. delegated admin registration), so we
  # enable all AWS-service access up front rather than piecemeal.
  aws_service_access_principals = [
    "cloudtrail.amazonaws.com",
    "config.amazonaws.com",
    # Config gates PutConfigurationAggregator behind config.amazonaws.com but
    # PutOrganizationConfigRule behind this SECOND principal. Registering a
    # delegated admin for it fails with ConstraintViolationException ("You must
    # enable service access before you delegate an administrator") unless it is
    # enabled here first. See 04-security-tooling/config.tf.
    "config-multiaccountsetup.amazonaws.com",
    "guardduty.amazonaws.com",
    "securityhub.amazonaws.com",
    "access-analyzer.amazonaws.com",
    "sso.amazonaws.com",
    "tagpolicies.tag.amazonaws.com",
  ]
}

# --- Top-level OUs -------------------------------------------------------

resource "aws_organizations_organizational_unit" "security" {
  name      = "Security"
  parent_id = aws_organizations_organization.this.roots[0].id
}

resource "aws_organizations_organizational_unit" "workloads" {
  name      = "Workloads"
  parent_id = aws_organizations_organization.this.roots[0].id
}

resource "aws_organizations_organizational_unit" "suspended" {
  name      = "Suspended"
  parent_id = aws_organizations_organization.this.roots[0].id
}

# --- Security OU children --------------------------------------------------

resource "aws_organizations_organizational_unit" "log_archive_ou" {
  name      = "LogArchive"
  parent_id = aws_organizations_organizational_unit.security.id
}

resource "aws_organizations_organizational_unit" "security_tooling_ou" {
  name      = "SecurityTooling"
  parent_id = aws_organizations_organizational_unit.security.id
}

# --- Workloads OU children --------------------------------------------------

resource "aws_organizations_organizational_unit" "prod_ou" {
  name      = "Prod"
  parent_id = aws_organizations_organizational_unit.workloads.id
}

resource "aws_organizations_organizational_unit" "dev_ou" {
  name      = "Dev"
  parent_id = aws_organizations_organizational_unit.workloads.id
}

# --- Accounts ----------------------------------------------------------
#
# close_on_deletion = false is deliberate: destroying one of these resources
# must never close a real AWS account. AWS limits closures in a rolling
# 30-day period to 250 member accounts or 20% of them, whichever is higher,
# up to 1,000. The email registered at closure can't be reused for another
# account, so change it first if you need it again. Plan teardown around
# moving accounts to the Suspended OU, not closing them.

resource "aws_organizations_account" "log_archive" {
  name      = "Log Archive"
  email     = var.log_archive_email
  parent_id = aws_organizations_organizational_unit.log_archive_ou.id
  role_name = var.org_admin_role_name

  close_on_deletion = false

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_organizations_account" "security_tooling" {
  name      = "Security Tooling"
  email     = var.security_tooling_email
  parent_id = aws_organizations_organizational_unit.security_tooling_ou.id
  role_name = var.org_admin_role_name

  close_on_deletion = false

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_organizations_account" "prod" {
  name      = "Prod"
  email     = var.prod_email
  parent_id = aws_organizations_organizational_unit.prod_ou.id
  role_name = var.org_admin_role_name

  close_on_deletion = false

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_organizations_account" "dev" {
  name      = "Dev"
  email     = var.dev_email
  parent_id = aws_organizations_organizational_unit.dev_ou.id
  role_name = var.org_admin_role_name

  close_on_deletion = false

  lifecycle {
    prevent_destroy = true
  }
}
