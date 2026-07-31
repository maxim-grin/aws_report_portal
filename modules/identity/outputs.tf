output "role_arn" {
  value = aws_iam_role.lambda_exec.arn
}

output "role_name" {
  description = "Used by the root module to attach project-specific IAM policies"
  value       = aws_iam_role.lambda_exec.name
}
