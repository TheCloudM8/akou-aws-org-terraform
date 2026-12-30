############################################
# Tag policy
#
# Standardizes the tag *keys* (not values you must use, though you can
# constrain those too) so that ABAC policies in 05-identity-center have
# something reliable to key off of. Without this, "tag-based access
# control" is only as strong as everyone spelling "Environment" the same
# way.
############################################

resource "aws_organizations_policy" "standard_tags" {
  name        = "standard-tags"
  description = "Standardize tag keys used for ABAC and cost allocation."
  type        = "TAG_POLICY"

  content = jsonencode({
    tags = {
      Environment = {
        tag_key = { "@@assign" = "Environment" }
        tag_value = {
          "@@assign" = ["prod", "dev", "shared-services"]
        }
        enforced_for = {
          "@@assign" = ["ec2:instance", "s3:bucket"]
        }
      }
      Owner = {
        tag_key = { "@@assign" = "Owner" }
      }
      CostCenter = {
        tag_key = { "@@assign" = "CostCenter" }
      }
    }
  })
}

resource "aws_organizations_policy_attachment" "standard_tags_root" {
  policy_id = aws_organizations_policy.standard_tags.id
  target_id = aws_organizations_organization.this.roots[0].id
}
