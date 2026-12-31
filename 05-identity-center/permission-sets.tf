############################################
# Instance-level configuration
#
# MFA for Identity Center is not manageable in the AWS provider (v5) - there
# is no resource for it. Configure it in the console under Settings ->
# Authentication, or via the API. Its absence here is a provider gap, not an
# oversight.

############################################

locals {
  instance_arn = tolist(data.aws_ssoadmin_instances.this.arns)[0]
}

############################################
# Administrator — full access, short-ish session, for break-glass and
# infra changes. Still never used for day-to-day workload access.
############################################

resource "aws_ssoadmin_permission_set" "administrator" {
  name             = "Administrator"
  instance_arn     = local.instance_arn
  session_duration = var.session_duration
}

resource "aws_ssoadmin_managed_policy_attachment" "administrator" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.administrator.arn
  managed_policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

############################################
# Developer — PowerUserAccess, capped by a permissions boundary. The
# boundary limits what this role itself can do. It does not carry over to
# roles a developer creates: PowerUserAccess doesn't allow creating IAM roles,
# and if you add that, also require the boundary on every new role with an
# iam:PermissionsBoundary condition.
############################################

resource "aws_ssoadmin_permission_set" "developer" {
  name             = "Developer"
  instance_arn     = local.instance_arn
  session_duration = var.session_duration
}

resource "aws_ssoadmin_managed_policy_attachment" "developer_poweruser" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.developer.arn
  managed_policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

# The boundary policy referenced here (DeveloperBoundary) is a customer
# managed policy that must already exist, by that exact name, in every
# account this permission set is assigned to (Identity Center pushes the
# reference, not the policy document itself, to each account).
resource "aws_ssoadmin_permissions_boundary_attachment" "developer" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.developer.arn

  permissions_boundary {
    customer_managed_policy_reference {
      name = "DeveloperBoundary"
      path = "/"
    }
  }
}

# ABAC: one policy instead of a role/permission-set per team. Depends on
# the tag policy from 01-organization actually standardizing the
# "Environment" and "Owner" keys used here — ABAC is only as strong as the
# tag hygiene backing it.
#
# This has to be a Deny. PowerUserAccess already allows these actions on every
# instance, so a tag-scoped Allow would restrict nothing. Instances with no
# Owner tag are denied too.
resource "aws_ssoadmin_permission_set_inline_policy" "developer_abac" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.developer.arn

  inline_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DenyInstancePowerActionsUnlessOwner"
        Effect = "Deny"
        Action = [
          "ec2:StartInstances",
          "ec2:StopInstances",
          "ec2:RebootInstances",
        ]
        Resource = "*"
        Condition = {
          StringNotEquals = {
            "aws:ResourceTag/Owner" = "$${aws:PrincipalTag/Owner}"
          }
        }
      }
    ]
  })
}

############################################
# Auditor — read-only, for the security team and compliance reviewers.
# Bucket/key policies these auditors need to read logs are scoped to this
# role's ARN specifically (see 02-log-archive), never to the account root.
############################################

resource "aws_ssoadmin_permission_set" "auditor" {
  name             = "Auditor"
  instance_arn     = local.instance_arn
  session_duration = var.session_duration
}

resource "aws_ssoadmin_managed_policy_attachment" "auditor" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.auditor.arn
  managed_policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}
############################################
# ABAC enablement
#
# The inline policy above keys off aws:PrincipalTag/Owner. That tag only
# exists if Identity Center is told to pass it as a session tag - enabling
# ABAC is a separate step from writing the condition. Without this resource
# there is no Owner value to compare an instance's tag against.
#
# ${path:userName} maps the Identity Center user name into the session tag,
# so a user named "alice" carries Owner=alice. Escaped as $${ so
# Terraform passes the literal through for AWS to interpolate.
############################################

resource "aws_ssoadmin_instance_access_control_attributes" "this" {
  instance_arn = local.instance_arn

  attribute {
    key = "Owner"
    value {
      source = ["$${path:userName}"]
    }
  }
}