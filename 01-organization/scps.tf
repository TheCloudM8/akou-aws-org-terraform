############################################
# Service Control Policies
#
# SCPs are a *ceiling*, not a grant — they never grant permissions by
# themselves. Do not detach FullAWSAccess: with it gone, the implicit deny
# takes over and only explicit allows survive, which usually means locking
# yourself out. SCPs never apply to the management account (including its
# root user) or to service-linked roles — that's exactly why the management
# account is the break-glass path when a policy goes wrong, and exactly why
# it should hold no workloads.
############################################

# --- Suspended OU: pre-staged containment --------------------------------
#
# Moving a compromised account into this OU is faster during an incident
# than writing a new policy from scratch. This is intentionally the only
# thing that touches the Suspended OU.

resource "aws_organizations_policy" "deny_all" {
  name        = "deny-all"
  description = "Full deny for quarantined accounts. Pre-staged so containment during an incident is a Move, not a policy-authoring exercise."
  type        = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "DenyAll"
        Effect   = "Deny"
        Action   = "*"
        Resource = "*"
      }
    ]
  })
}

resource "aws_organizations_policy_attachment" "deny_all_suspended" {
  policy_id = aws_organizations_policy.deny_all.id
  target_id = aws_organizations_organizational_unit.suspended.id
}

# --- Workloads OU: require IMDSv2 ----------------------------------------
#
# IMDSv1 is the classic SSRF-to-credential-theft path (an SSRF vulnerability
# in an app can be used to reach the instance metadata endpoint and steal
# the instance role's temporary credentials). This SCP denies launching or
# modifying instances in a way that would leave IMDSv1 available.

resource "aws_organizations_policy" "require_imdsv2" {
  name        = "require-imdsv2"
  description = "Deny running or modifying EC2 instances without IMDSv2 required."
  type        = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DenyRunInstancesWithoutIMDSv2"
        Effect = "Deny"
        Action = "ec2:RunInstances"
        Resource = [
          "arn:aws:ec2:*:*:instance/*"
        ]
        Condition = {
          StringNotEquals = {
            "ec2:MetadataHttpTokens" = "required"
          }
        }
      },
      {
        # ec2:Attribute/HttpTokens is the value being requested. The Null
        # check limits the deny to calls that actually set HttpTokens, so
        # other metadata options can still be changed.
        Sid      = "DenyModifyInstanceMetadataToOptional"
        Effect   = "Deny"
        Action   = "ec2:ModifyInstanceMetadataOptions"
        Resource = "arn:aws:ec2:*:*:instance/*"
        Condition = {
          StringNotEquals = {
            "ec2:Attribute/HttpTokens" = "required"
          }
          Null = {
            "ec2:Attribute/HttpTokens" = "false"
          }
        }
      }
    ]
  })
}

resource "aws_organizations_policy_attachment" "require_imdsv2_workloads" {
  policy_id = aws_organizations_policy.require_imdsv2.id
  target_id = aws_organizations_organizational_unit.workloads.id
}

# --- Workloads OU: protect the security baseline --------------------------
#
# Member accounts can't be trusted to leave their own detective controls
# alone. This denies the specific disable/delete calls against the org
# CloudTrail trail, GuardDuty detector, Config recorder, and Config delivery
# channel from within member accounts. (The org trail is also independently
# un-disable-able by members because it's an organization trail — this is
# defense in depth, and it's the layer that also covers Config/GuardDuty.)

resource "aws_organizations_policy" "protect_security_baseline" {
  name        = "protect-security-baseline"
  description = "Deny member accounts from disabling CloudTrail, Config, or GuardDuty."
  type        = "SERVICE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DenyDisableCloudTrail"
        Effect = "Deny"
        Action = [
          "cloudtrail:StopLogging",
          "cloudtrail:DeleteTrail",
          "cloudtrail:UpdateTrail",
        ]
        Resource = "*"
      },
      {
        Sid    = "DenyDisableConfig"
        Effect = "Deny"
        Action = [
          "config:StopConfigurationRecorder",
          "config:DeleteConfigurationRecorder",
          "config:DeleteDeliveryChannel",
        ]
        Resource = "*"
      },
      {
        Sid    = "DenyDisableGuardDuty"
        Effect = "Deny"
        Action = [
          "guardduty:DeleteDetector",
          "guardduty:DisassociateFromAdministratorAccount",
          "guardduty:DisassociateFromMasterAccount", # older name, still a valid action
          "guardduty:UpdateDetector",
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_organizations_policy_attachment" "protect_security_baseline_workloads" {
  policy_id = aws_organizations_policy.protect_security_baseline.id
  target_id = aws_organizations_organizational_unit.workloads.id
}
