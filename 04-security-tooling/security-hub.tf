############################################
# Security Hub CSPM — enabled in the delegated admin account, with cross-region
# aggregation so findings from every enabled region roll up to one place.
#
# Security Hub CSPM standards are backed by Config rules. If Config isn't
# recording a resource, the corresponding control shows NO_DATA — not
# "passing." That's a common trap: NO_DATA is an absence of evidence, not
# evidence of compliance.
############################################

resource "aws_securityhub_account" "this" {
  auto_enable_controls     = true
  enable_default_standards = false

  depends_on = [aws_securityhub_organization_admin_account.this]
}

resource "aws_securityhub_organization_configuration" "this" {
  auto_enable           = false
  auto_enable_standards = "NONE"

  organization_configuration {
    configuration_type = "CENTRAL"
  }

  depends_on = [
    aws_securityhub_finding_aggregator.this,
    aws_securityhub_organization_admin_account.this,
  ]
}

resource "aws_securityhub_finding_aggregator" "this" {
  linking_mode = "ALL_REGIONS"

  depends_on = [aws_securityhub_account.this]
}
# ---------------------------------------------------------------------------
# Org structure lookup
# ---------------------------------------------------------------------------
data "aws_partition" "current" {}
data "aws_region" "current" {}

data "aws_organizations_organization" "this" {
  provider = aws.management
}

data "aws_organizations_organizational_units" "root" {
  provider  = aws.management
  parent_id = data.aws_organizations_organization.this.roots[0].id
}

# Prod and Dev are nested under Workloads, so the root lookup can't see them.
data "aws_organizations_organizational_units" "workloads" {
  provider  = aws.management
  parent_id = local.ou_ids_root["Workloads"]
}

locals {
  root_id = data.aws_organizations_organization.this.roots[0].id

  ou_ids_root = {
    for ou in data.aws_organizations_organizational_units.root.children :
    ou.name => ou.id
  }

  ou_ids_workloads = {
    for ou in data.aws_organizations_organizational_units.workloads.children :
    ou.name => ou.id
  }

  ou_ids = merge(local.ou_ids_root, local.ou_ids_workloads)

  fsbp_arn = "arn:${data.aws_partition.current.partition}:securityhub:${data.aws_region.current.name}::standards/aws-foundational-security-best-practices/v/1.0.0"
  cis_arn  = "arn:${data.aws_partition.current.partition}:securityhub:${data.aws_region.current.name}::standards/cis-aws-foundations-benchmark/v/1.4.0"
}

# ---------------------------------------------------------------------------
# Root baseline — inherited by everything not overridden below.
# ---------------------------------------------------------------------------
resource "aws_securityhub_configuration_policy" "baseline" {
  name = "org-baseline"
  # Description is validated against ^[a-zA-Z0-9_/(),.?! -]*$ by the service.
  # Note the API reference publishes the looser pattern .*\S.* — it is wrong.
  # "+" is rejected, hence "and" rather than "FSBP + CIS".
  description = "Security Hub on, FSBP and CIS 1.4.0, all controls enabled"

  configuration_policy {
    service_enabled       = true
    enabled_standard_arns = [local.fsbp_arn, local.cis_arn]

    security_controls_configuration {
      disabled_control_identifiers = []
    }
  }

  depends_on = [aws_securityhub_organization_configuration.this]
}

resource "time_sleep" "policy_propagation" {
  depends_on      = [aws_securityhub_configuration_policy.baseline]
  create_duration = "10s"
}

resource "aws_securityhub_configuration_policy_association" "root" {
  target_id = local.root_id
  policy_id = aws_securityhub_configuration_policy.baseline.id

  depends_on = [time_sleep.policy_propagation]
}

# ---------------------------------------------------------------------------
# Per-OU overrides
# ---------------------------------------------------------------------------
resource "aws_securityhub_configuration_policy" "ou" {
  for_each = var.securityhub_ou_policies

  name        = "${lower(each.key)}-baseline"
  description = "Security Hub policy for the ${each.key} OU"

  configuration_policy {
    service_enabled = each.value.service_enabled

    enabled_standard_arns = each.value.service_enabled ? [
      for s in each.value.standards : lookup({
        fsbp = local.fsbp_arn
        cis  = local.cis_arn
      }, s)
    ] : []

    dynamic "security_controls_configuration" {
      for_each = each.value.service_enabled ? [1] : []
      content {
        disabled_control_identifiers = each.value.disabled_controls
      }
    }
  }

  depends_on = [aws_securityhub_organization_configuration.this]
}

resource "aws_securityhub_configuration_policy_association" "ou" {
  for_each = var.securityhub_ou_policies

  target_id = local.ou_ids[each.key]
  policy_id = aws_securityhub_configuration_policy.ou[each.key].id

  depends_on = [time_sleep.policy_propagation]
}