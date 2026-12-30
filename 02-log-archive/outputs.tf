output "log_archive_bucket" {
  value = aws_s3_bucket.log_archive.bucket
}

output "log_archive_bucket_arn" {
  value = aws_s3_bucket.log_archive.arn
}

output "log_archive_kms_key_arn" {
  value = aws_kms_key.log_archive.arn
}
