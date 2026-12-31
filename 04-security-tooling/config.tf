############################################
# AWS Config — org-wide aggregation and organization managed rules.
#
# Config answers "what is the resource's state over time"; CloudTrail
# answers "who called the API." They're complementary, not overlapping —
# a question about drift/state points to Config, a question about who did
# something points to CloudTrail.
#
# Delegation gotcha worth knowing cold: Config gates its two org-level APIs
# behind TWO DIFFERENT service principals, and registering one does not
# register the other.
#
#   config.amazonaws.com                 -> PutConfigurationAggregator
#   config-multiaccountsetup.amazonaws.com -> PutOrganizationConfigRule
#                                            (and organization conformance packs)
#
# Registering only the first is the common mistake: the aggregator builds
# fine, then every organization rule fails with
# OrganizationAccessDeniedException ("can be only made by AWS Organization's
# master account or delegated administrator") — which reads like a
# credentials problem but is actually a missing second registration.
# Source: PutOrganizationConfigRule API reference.
############################################

# Registration is an Organizations call; the delegated admin can't make
# Config org-level calls until it lands, and there's a propagation gap after.
resource "time_sleep" "config_delegation" {
  depends_on = [
    aws_organizations_delegated_administrator.config,
    aws_organizations_delegated_administrator.config_multiaccount,
  ]
  create_duration = "15s"
}

# The organization aggregator needs a service-linked role to read config data
# across every member account. Create it explicitly rather than relying on it
# existing already.
#
# NOTE: this is AWSServiceRoleForConfig (service principal config.amazonaws.com)
# and that is correct for the aggregator. It is NOT
# AWSServiceRoleForConfigMultiAccountSetup — that second role is created by AWS
# itself on the first PutOrganizationConfigRule call ("creates a service-linked
# role AWSServiceRoleForConfigMultiAccountSetup ... only when the role does not
# exist in the caller account"), so it must not be declared here or the two
# will race.
#
# If this role already exists in the account (e.g. Config was ever set up by
# hand, or via the console, before this ran), Terraform will error on create.
# Import it instead:
#   terraform import aws_iam_service_linked_role.config_multi_account \
#     arn:aws:iam::<account-id>:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig
resource "aws_iam_service_linked_role" "config_multi_account" {
  aws_service_name = "config.amazonaws.com"
}

resource "aws_config_configuration_aggregator" "org" {
  name = "org-aggregator"

  organization_aggregation_source {
    all_regions = true
    role_arn    = aws_iam_service_linked_role.config_multi_account.arn
  }

  depends_on = [time_sleep.config_delegation]
}

# --- A representative set of organization managed rules ------------------
# Detective only, by themselves — pair with SSM Automation documents or
# Lambda remediation via Config remediation configurations to make these
# corrective instead of just detective.
#
# Prerequisite: these rules need a running Config recorder in every member
# account, and nothing in this repo creates one. Without it, each account
# reports NoAvailableConfigurationRecorder and the apply times out.

resource "aws_config_organization_managed_rule" "cloudtrail_enabled" {
  name            = "org-cloudtrail-enabled"
  rule_identifier = "CLOUD_TRAIL_ENABLED"

  depends_on = [time_sleep.config_delegation]
}

resource "aws_config_organization_managed_rule" "guardduty_enabled_centralized" {
  name            = "org-guardduty-enabled-centralized"
  rule_identifier = "GUARDDUTY_ENABLED_CENTRALIZED"

  depends_on = [time_sleep.config_delegation]
}

resource "aws_config_organization_managed_rule" "s3_bucket_public_read_prohibited" {
  name            = "org-s3-bucket-public-read-prohibited"
  rule_identifier = "S3_BUCKET_PUBLIC_READ_PROHIBITED"

  depends_on = [time_sleep.config_delegation]
}

resource "aws_config_organization_managed_rule" "restricted_incoming_traffic" {
  name            = "org-restricted-ssh"
  rule_identifier = "INCOMING_SSH_DISABLED"

  depends_on = [time_sleep.config_delegation]
}

resource "aws_config_organization_managed_rule" "root_account_mfa_enabled" {
  name            = "org-root-account-mfa-enabled"
  rule_identifier = "ROOT_ACCOUNT_MFA_ENABLED"

  depends_on = [time_sleep.config_delegation]
}
