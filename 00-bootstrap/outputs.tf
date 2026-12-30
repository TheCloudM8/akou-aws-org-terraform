output "backend_bucket" {
  description = "Bucket name to paste into every later phase's backend config."
  value       = aws_s3_bucket.backend.bucket
}
