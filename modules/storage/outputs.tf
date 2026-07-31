output "bucket_name" {
  value = aws_s3_bucket.reports.id
}

output "bucket_arn" {
  description = "Used by the root module's IAM policy for the Lambda role"
  value       = aws_s3_bucket.reports.arn
}
