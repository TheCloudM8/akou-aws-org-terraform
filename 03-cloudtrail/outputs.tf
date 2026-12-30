output "trail_arn" {
  value = aws_cloudtrail.org.arn
}

output "security_alarms_topic_arn" {
  value = aws_sns_topic.security_alarms.arn
}
