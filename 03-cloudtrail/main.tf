############################################
# CloudWatch Logs destination
#
# Two copies of every event exist on purpose: the S3 copy (in the log
# archive bucket, phase 02) is the durable retention layer with Object Lock
# protecting it from deletion. This CloudWatch Logs copy is the *detection*
# layer — metric filters and alarms can only run against CloudWatch Logs,
# not directly against S3.
############################################
data "aws_caller_identity" "current" {}

resource "aws_cloudwatch_log_group" "org_trail" {
  name              = "/org-cloudtrail/management-events"
  retention_in_days = var.log_retention_days
}

resource "aws_iam_role" "cloudtrail_to_cloudwatch" {
  name = "cloudtrail-to-cloudwatch-logs"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "aws:SourceArn" = "arn:aws:cloudtrail:${var.region}:${data.aws_caller_identity.current.account_id}:trail/${var.org_trail_name}"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "cloudtrail_to_cloudwatch" {
  name = "deliver-to-log-group"
  role = aws_iam_role.cloudtrail_to_cloudwatch.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
        ]
        Resource = "${aws_cloudwatch_log_group.org_trail.arn}:*"
      }
    ]
  })
}

############################################
# Organization trail
#
# is_organization_trail covers current and future member accounts, and
# members cannot disable it locally — that's the whole point of putting it
# here instead of a trail per account. Log file validation produces signed
# hourly digests: this is how you *prove* logs weren't altered after
# delivery, distinct from Object Lock (which only stops deletion).
############################################

resource "aws_cloudtrail" "org" {
  # Must match org_trail_name in 02-log-archive: the bucket and key policies
  # there only allow CloudTrail writes with aws:SourceArn for this trail.
  name = var.org_trail_name

  s3_bucket_name = var.log_archive_bucket
  kms_key_id     = var.log_archive_kms_key_arn

  is_organization_trail         = true
  is_multi_region_trail         = true
  enable_log_file_validation    = true
  include_global_service_events = true

  cloud_watch_logs_group_arn = "${aws_cloudwatch_log_group.org_trail.arn}:*"
  cloud_watch_logs_role_arn  = aws_iam_role.cloudtrail_to_cloudwatch.arn

  # Data events are the expensive part of CloudTrail — management events on
  # the first trail in an account are free, but object-level S3 data events
  # are billed per event. Scoping this to just the log archive bucket (so
  # you can detect tampering with your own logs) keeps cost bounded instead
  # of paying for data-event coverage across every bucket in the org.
  advanced_event_selector {
    name = "Log data-plane access to the log archive bucket only"

    field_selector {
      field  = "eventCategory"
      equals = ["Data"]
    }
    field_selector {
      field  = "resources.type"
      equals = ["AWS::S3::Object"]
    }
    field_selector {
      field       = "resources.ARN"
      starts_with = ["${var.log_archive_bucket_arn}/"]
    }
  }

  advanced_event_selector {
    name = "All management events"
    field_selector {
      field  = "eventCategory"
      equals = ["Management"]
    }
  }

  depends_on = [aws_iam_role_policy.cloudtrail_to_cloudwatch]
}

############################################
# Alarming: CloudTrail -> CloudWatch Logs -> metric filter -> alarm -> SNS
############################################

resource "aws_sns_topic" "security_alarms" {
  name = "security-alarms"
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.security_alarms.arn
  protocol  = "email"
  endpoint  = var.alarm_notification_email
}

# --- Root account usage ---------------------------------------------------
# The management account holds no workloads and SCPs don't apply to it, so
# any root-user activity anywhere in the org is inherently notable.

resource "aws_cloudwatch_log_metric_filter" "root_usage" {
  name           = "root-account-usage"
  log_group_name = aws_cloudwatch_log_group.org_trail.name
  pattern        = "{ $.userIdentity.type = \"Root\" && $.userIdentity.invokedBy NOT EXISTS && $.eventType != \"AwsServiceEvent\" }"

  metric_transformation {
    name      = "RootAccountUsage"
    namespace = "SecurityMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "root_usage" {
  alarm_name          = "root-account-usage"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = aws_cloudwatch_log_metric_filter.root_usage.metric_transformation[0].name
  namespace           = aws_cloudwatch_log_metric_filter.root_usage.metric_transformation[0].namespace
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_actions       = [aws_sns_topic.security_alarms.arn]
  treat_missing_data  = "notBreaching"
}

# --- Unauthorized API calls -------------------------------------------------

resource "aws_cloudwatch_log_metric_filter" "unauthorized_api_calls" {
  name           = "unauthorized-api-calls"
  log_group_name = aws_cloudwatch_log_group.org_trail.name
  pattern        = "{ (($.errorCode = \"*UnauthorizedAccess*\") || ($.errorCode = \"AccessDenied*\")) && ($.userIdentity.type != \"AWSService\") }"

  metric_transformation {
    name      = "UnauthorizedApiCalls"
    namespace = "SecurityMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "unauthorized_api_calls" {
  alarm_name          = "unauthorized-api-calls"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = aws_cloudwatch_log_metric_filter.unauthorized_api_calls.metric_transformation[0].name
  namespace           = aws_cloudwatch_log_metric_filter.unauthorized_api_calls.metric_transformation[0].namespace
  period              = 300
  statistic           = "Sum"
  threshold           = 5 # a handful of denied calls is normal noise; a burst is not
  alarm_actions       = [aws_sns_topic.security_alarms.arn]
  treat_missing_data  = "notBreaching"
}

# --- IAM policy changes -----------------------------------------------------

resource "aws_cloudwatch_log_metric_filter" "iam_policy_changes" {
  name           = "iam-policy-changes"
  log_group_name = aws_cloudwatch_log_group.org_trail.name
  pattern        = "{ ($.eventName = DeleteGroupPolicy) || ($.eventName = DeleteRolePolicy) || ($.eventName = DeleteUserPolicy) || ($.eventName = PutGroupPolicy) || ($.eventName = PutRolePolicy) || ($.eventName = PutUserPolicy) || ($.eventName = CreatePolicy) || ($.eventName = DeletePolicy) || ($.eventName = CreatePolicyVersion) || ($.eventName = DeletePolicyVersion) || ($.eventName = AttachRolePolicy) || ($.eventName = DetachRolePolicy) || ($.eventName = AttachUserPolicy) || ($.eventName = DetachUserPolicy) || ($.eventName = AttachGroupPolicy) || ($.eventName = DetachGroupPolicy) }"

  metric_transformation {
    name      = "IAMPolicyChanges"
    namespace = "SecurityMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "iam_policy_changes" {
  alarm_name          = "iam-policy-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = aws_cloudwatch_log_metric_filter.iam_policy_changes.metric_transformation[0].name
  namespace           = aws_cloudwatch_log_metric_filter.iam_policy_changes.metric_transformation[0].namespace
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_actions       = [aws_sns_topic.security_alarms.arn]
  treat_missing_data  = "notBreaching"
}
# --- High-value security events ---------------------------------------------
# Credential creation, trail tampering, KMS destruction. Rare by nature, so
# threshold 1 — each one earns a look. Trail tampering is the important one:
# stopping the logging is a standard first move after credential theft.

resource "aws_cloudwatch_log_metric_filter" "high_value_events" {
  name           = "high-value-security-events"
  log_group_name = aws_cloudwatch_log_group.org_trail.name
  pattern        = "{ ($.eventName = CreateUser) || ($.eventName = CreateAccessKey) || ($.eventName = CreateLoginProfile) || ($.eventName = DeleteTrail) || ($.eventName = StopLogging) || ($.eventName = UpdateTrail) || ($.eventName = PutEventSelectors) || ($.eventName = DisableKey) || ($.eventName = ScheduleKeyDeletion) || ($.eventName = PutKeyPolicy) }"

  metric_transformation {
    name      = "HighValueSecurityEvents"
    namespace = "SecurityMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "high_value_events" {
  alarm_name          = "high-value-security-events"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = aws_cloudwatch_log_metric_filter.high_value_events.metric_transformation[0].name
  namespace           = aws_cloudwatch_log_metric_filter.high_value_events.metric_transformation[0].namespace
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_actions       = [aws_sns_topic.security_alarms.arn]
  treat_missing_data  = "notBreaching"
}