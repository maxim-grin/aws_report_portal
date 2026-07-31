output "user_pool_id" {
  value = aws_cognito_user_pool.main.id
}

output "user_pool_client_id" {
  description = "Used by the client app and as the JWT audience at API Gateway"
  value       = aws_cognito_user_pool_client.web.id
}

output "issuer" {
  description = "JWT issuer URL — used by API Gateway's Cognito JWT authorizer"
  value       = aws_cognito_user_pool.main.endpoint != null ? "https://${aws_cognito_user_pool.main.endpoint}" : null
}
