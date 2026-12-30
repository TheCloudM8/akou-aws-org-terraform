############################################
# IAM Access Analyzer — organization-level analyzer, delegated to Security
# Tooling. Surfaces resources (roles, buckets, keys, etc.) shared with
# principals outside the org — the same "external principal" problem RCPs
# guard against, from a detective angle instead of a preventive one.
############################################

# An ORGANIZATION analyzer takes the whole org as its zone of trust, so
# Access Analyzer needs its service-linked role (AWSServiceRoleForAccessAnalyzer,
# trusted principal access-analyzer.amazonaws.com) present in the MANAGEMENT
# account, not just in the account running the analyzer.
#
# Normally you never create this by hand — "you don't need to manually create a
# service-linked role ... IAM Access Analyzer creates the service-linked role
# for you." But that auto-creation happens in the CALLING account. Here the
# caller is the delegated admin (Security Tooling), so Access Analyzer creates
# the role there and cannot reach into the management account to create it.
# CreateAnalyzer then fails with:
#
#   ConflictException: Access Analyzer Service Linked Role is not in the
#   organizational management account
#
# which is a literal statement of the missing prerequisite, not a race.
# Creating it explicitly against aws.management closes the gap.
resource "aws_iam_service_linked_role" "access_analyzer_mgmt" {
  provider         = aws.management
  aws_service_name = "access-analyzer.amazonaws.com"
}

# Both the Organizations registration and the IAM role above need to propagate
# before CreateAnalyzer will see them.
# triggers, not just depends_on. A time_sleep already in state is NOT re-run
# when something is added to its depends_on, so on a partial re-apply the wait
# silently evaporates and CreateAnalyzer fires ~1s after the SLR is created --
# which is how this failed the first time even with the dependency wired up.
# Keying triggers to the role id forces the wait to re-run whenever the role is
# (re)created, which is exactly when the propagation gap actually exists.
resource "time_sleep" "access_analyzer_delegation" {
  triggers = {
    slr_id = aws_iam_service_linked_role.access_analyzer_mgmt.id
  }

  depends_on = [
    aws_organizations_delegated_administrator.access_analyzer,
    aws_iam_service_linked_role.access_analyzer_mgmt,
  ]
  create_duration = "30s"
}

resource "aws_accessanalyzer_analyzer" "organization" {
  analyzer_name = "org-analyzer"
  type          = "ORGANIZATION"

  depends_on = [time_sleep.access_analyzer_delegation]
}
