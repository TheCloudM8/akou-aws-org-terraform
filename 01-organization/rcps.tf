############################################
# Resource Control Policies
#
# The distinction that matters on the exam: an SCP is a ceiling on *your*
# principals — it does nothing against an external, non-org principal that
# a misconfigured resource policy grants access to. An RCP is a ceiling on
# *your resources*, regardless of who is calling. This is the control that
# stops "someone attached an overly broad bucket/key policy" from actually
# exposing data to a non-org principal.
#
# RCPs only apply to services that support them. The list has grown well
# beyond the launch set (S3, KMS, SQS, Secrets Manager, STS) that this policy
# covers, so check the AWS docs before extending it. RCPs are not a general
# replacement for SCPs.
############################################

resource "aws_organizations_policy" "org_resource_perimeter" {
  name        = "org-resource-perimeter"
  description = "Deny access to org resources from principals outside the organization, except AWS service principals acting on the org's behalf."
  type        = "RESOURCE_CONTROL_POLICY"

  content = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyNonOrgPrincipals"
        Effect    = "Deny"
        Principal = "*"
        # NOTE: sts:AssumeRole only, NOT sts:*.
        #
        # sts:AssumeRoleWithSAML and sts:AssumeRoleWithWebIdentity are
        # federation ENTRY POINTS: they are what creates a principal, so at
        # evaluation time there is no principal yet and aws:PrincipalOrgID is
        # absent. Combined with StringNotEqualsIfExists in a Deny, an absent
        # key evaluates TRUE -- the IAM docs state it outright: "If you are
        # using an Effect: Deny element with a negated condition operator like
        # StringNotEqualsIfExists, the request is still denied even if the
        # condition key is not present."
        #
        # With sts:* here, every IAM Identity Center sign-in into a member
        # account was denied ("Not authorized to perform sts:AssumeRoleWithSAML"),
        # which surfaces in the AWS access portal as a bare "No access".
        #
        # This cannot be fixed by exempting aws:PrincipalArn: that key is also
        # absent on this call (the SSO role is the RESOURCE, not the principal),
        # and negated ARN operators likewise return true on a missing key.
        #
        # sts:TagSession is excluded for the same reason -- Identity Center
        # passes session tags during federation for ABAC.
        #
        # Who may federate in is enforced by the role's trust policy, which
        # names the SAML provider explicitly. That is the right control for
        # this path. The perimeter still covers cross-account sts:AssumeRole,
        # where a real principal exists and aws:PrincipalOrgID is populated.
        Action   = ["s3:*", "sqs:*", "kms:*", "secretsmanager:*", "sts:AssumeRole"]
        Resource = "*"
        Condition = {
          StringNotEqualsIfExists = {
            "aws:PrincipalOrgID" = aws_organizations_organization.this.id
          }
          BoolIfExists = {
            "aws:PrincipalIsAWSService" = "false"
          }
        }
      }
    ]
  })
}

resource "aws_organizations_policy_attachment" "org_resource_perimeter_root" {
  policy_id = aws_organizations_policy.org_resource_perimeter.id
  target_id = aws_organizations_organization.this.roots[0].id
}
