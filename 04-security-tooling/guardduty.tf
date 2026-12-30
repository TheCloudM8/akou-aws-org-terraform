############################################
# GuardDuty — detector lives in the delegated admin (Security Tooling)
# account; the organization configuration is what auto-enrolls members.
############################################

resource "aws_guardduty_detector" "this" {
  enable = true

  datasources {
    s3_logs {
      enable = true
    }
    kubernetes {
      audit_logs {
        enable = true
      }
    }
    malware_protection {
      scan_ec2_instance_with_findings {
        ebs_volumes {
          enable = true
        }
      }
    }
  }

  depends_on = [aws_guardduty_organization_admin_account.this]
}

resource "aws_guardduty_organization_configuration" "this" {
  detector_id = aws_guardduty_detector.this.id

  # "...and any accounts added in the future" is the exam's tell for this
  # setting. Without ALL, new accounts land unprotected until someone
  # remembers to flip GuardDuty on by hand.
  auto_enable_organization_members = "ALL"

  datasources {
    s3_logs {
      auto_enable = true
    }
    kubernetes {
      audit_logs {
        enable = true
      }
    }
  }
}


# --- Automated remediation: GuardDuty -> EventBridge -> Lambda/SSM --------
#
# This is the canonical pattern tested repeatedly: high-severity findings
# should not wait for a human to notice an SNS email. The Lambda/SSM
# document itself is intentionally out of scope here (it's incident- and
# environment-specific) — this wires the trigger.

resource "aws_cloudwatch_event_rule" "guardduty_high_severity" {
  name        = "guardduty-high-severity-findings"
  description = "Findings with severity >= 7 (High/Critical)"

  event_pattern = jsonencode({
    source      = ["aws.guardduty"]
    detail-type = ["GuardDuty Finding"]
    detail = {
      severity = [{ numeric = [">=", 7] }]
    }
  })
}

resource "aws_sns_topic" "guardduty_high_severity" {
  name = "guardduty-high-severity-findings"
}

resource "aws_cloudwatch_event_target" "guardduty_to_sns" {
  rule      = aws_cloudwatch_event_rule.guardduty_high_severity.name
  target_id = "notify-security-team"
  arn       = aws_sns_topic.guardduty_high_severity.arn
}

resource "aws_sns_topic_policy" "guardduty_high_severity" {
  arn = aws_sns_topic.guardduty_high_severity.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowEventBridgePublish"
        Effect    = "Allow"
        Principal = { Service = "events.amazonaws.com" }
        Action    = "sns:Publish"
        Resource  = aws_sns_topic.guardduty_high_severity.arn
        Condition = {
          ArnEquals = { "aws:SourceArn" = aws_cloudwatch_event_rule.guardduty_high_severity.arn }
        }
      }
    ]
  })
}

# Wire aws_cloudwatch_event_target's arn to a Lambda function ARN instead
# (or in addition) once you have specific remediation automation to run.
