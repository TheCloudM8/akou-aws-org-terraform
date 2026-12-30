############################################
# Account assignments
#
# Multiple accounts + human access is the signal for Identity Center over
# IAM users - this is that mapping made concrete: which group gets which
# permission set, in which account.
#
# Keyed by a stable string, not a list index. With index keys, removing one
# entry re-keys every entry after it and Terraform destroys and recreates
# assignments that did not change.
############################################

locals {
  assignments = {
    "admins-prod" = {
      group          = data.aws_identitystore_group.admins.group_id
      permission_set = aws_ssoadmin_permission_set.administrator.arn
      account        = var.prod_account_id
    }
    "admins-dev" = {
      group          = data.aws_identitystore_group.admins.group_id
      permission_set = aws_ssoadmin_permission_set.administrator.arn
      account        = var.dev_account_id
    }
    "admins-tooling" = {
      group          = data.aws_identitystore_group.admins.group_id
      permission_set = aws_ssoadmin_permission_set.administrator.arn
      account        = var.security_tooling_account_id
    }
    "developers-dev" = {
      group          = data.aws_identitystore_group.developers.group_id
      permission_set = aws_ssoadmin_permission_set.developer.arn
      account        = var.dev_account_id
    }
    "auditors-prod" = {
      group          = data.aws_identitystore_group.auditors.group_id
      permission_set = aws_ssoadmin_permission_set.auditor.arn
      account        = var.prod_account_id
    }
    "auditors-dev" = {
      group          = data.aws_identitystore_group.auditors.group_id
      permission_set = aws_ssoadmin_permission_set.auditor.arn
      account        = var.dev_account_id
    }
    "auditors-tooling" = {
      group          = data.aws_identitystore_group.auditors.group_id
      permission_set = aws_ssoadmin_permission_set.auditor.arn
      account        = var.security_tooling_account_id
    }
  }
}

resource "aws_ssoadmin_account_assignment" "this" {
  for_each = local.assignments

  instance_arn       = local.instance_arn
  permission_set_arn = each.value.permission_set

  principal_id   = each.value.group
  principal_type = "GROUP"

  target_id   = each.value.account
  target_type = "AWS_ACCOUNT"
}