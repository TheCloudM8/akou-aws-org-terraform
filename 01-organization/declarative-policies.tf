############################################
# Declarative policies (EC2)
#
# An SCP denies a specific API call. A declarative policy sets *desired
# state* directly on the service, and that state is enforced — including
# against future API surface the policy's author never anticipated.
#
# Schema notes (verified against AWS docs, Sept 2026):
#   - Every leaf value wraps in {"@@assign": "value"} — same management
#     policy grammar as tag policies.
#   - serial_console_access uses "status", not "state".
#   - vpc_block_public_access nests: internet_gateway_block -> mode.
#   - Numeric values are strings ("2", not 2).
#   - snapshot_block_public_access is NOT a supported declarative
#     attribute. Supported: exception_message, vpc_block_public_access,
#     serial_console_access, image_block_public_access,
#     allowed_images_settings, instance_metadata_defaults.
############################################

resource "aws_organizations_policy" "ec2_baseline" {
  name        = "ec2-declarative-baseline"
  description = "Desired-state EC2 configuration: no public AMI sharing, IMDSv2 by default, VPC public ingress blocked."
  type        = "DECLARATIVE_POLICY_EC2"

  content = jsonencode({
    ec2_attributes = {
      image_block_public_access = {
        state = { "@@assign" = "block_new_sharing" }
      }
      serial_console_access = {
        status = { "@@assign" = "disabled" }
      }
      snapshot_block_public_access = {
        state = { "@@assign" = "block_new_sharing" }
      }
      instance_metadata_defaults = {
        http_tokens                 = { "@@assign" = "required" }
        http_put_response_hop_limit = { "@@assign" = "2" }
        http_endpoint               = { "@@assign" = "enabled" }
        instance_metadata_tags      = { "@@assign" = "no_preference" }
      }
      vpc_block_public_access = {
        internet_gateway_block = {
          mode               = { "@@assign" = "block_ingress" }
          exclusions_allowed = { "@@assign" = "enabled" }
        }
      }
    }
  })
}

resource "aws_organizations_policy_attachment" "ec2_baseline_workloads" {
  policy_id = aws_organizations_policy.ec2_baseline.id
  target_id = aws_organizations_organizational_unit.workloads.id
}