output "table_name" {
  value = aws_dynamodb_table.reports.name
}

output "table_arn" {
  description = "Used by the root module's IAM policy for the Lambda role"
  value       = aws_dynamodb_table.reports.arn
}
