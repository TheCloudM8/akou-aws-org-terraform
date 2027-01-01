variable "region" {
  type    = string
  default = "us-east-1"
}

variable "log_archive_bucket" {
  description = "Output from 02-log-archive: log_archive_bucket."
  type        = string
}

variable "log_archive_kms_key_arn" {
  description = "Output from 02-log-archive: log_archive_kms_key_arn."
  type        = string
}

variable "log_archive_bucket_arn" {
  description = "Output from 02-log-archive: log_archive_bucket_arn. Used to scope data-event logging to just this bucket."
  type        = string
}

variable "alarm_notification_email" {
  description = "Email to subscribe to the security alarms SNS topic."
  type        = string
}

variable "log_retention_days" {
  description = "Retention for the CloudWatch Logs copy of trail events. The S3 copy (in the log archive bucket) is the long-term retention layer; this is the detection layer, so it doesn't need to match."
  type        = number
  default     = 90
}

variable "org_trail_name" {
  description = "Name of the organization trail. Must match org_trail_name in 02-log-archive, which scopes the bucket and KMS key grants to this trail with aws:SourceArn."
  type        = string
  default     = "org-trail"
}
