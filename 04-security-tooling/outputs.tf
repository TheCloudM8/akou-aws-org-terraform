output "guardduty_detector_id" {
  value = aws_guardduty_detector.this.id
}

output "config_aggregator_name" {
  value = aws_config_configuration_aggregator.org.name
}

output "access_analyzer_arn" {
  value = aws_accessanalyzer_analyzer.organization.arn
}
