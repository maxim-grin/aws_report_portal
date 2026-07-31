output "function_name" {
  value = aws_lambda_function.main.function_name
}

output "function_arn" {
  value = aws_lambda_function.main.arn
}

output "invoke_arn" {
  description = "Used by API Gateway's Lambda integration"
  value       = aws_lambda_function.main.invoke_arn
}
