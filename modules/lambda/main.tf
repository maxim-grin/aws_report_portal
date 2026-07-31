resource "aws_lambda_function" "main" {
  function_name = "${var.prefix}-reports"
  role          = var.role_arn

  runtime = "python3.12"
  handler = "main.handler"

  # Built and packaged separately from this Terraform
  # See app/build.sh
  filename         = var.lambda_package_path
  source_code_hash = filebase64sha256(var.lambda_package_path)

  timeout     = 30
  memory_size = 256

  environment {
    variables = {
      REPORTS_TABLE_NAME  = var.reports_table_name
      REPORTS_BUCKET_NAME = var.reports_bucket_name
      SES_SENDER_ADDRESS  = var.ses_sender_address
      COGNITO_USER_POOL_ID = var.cognito_user_pool_id
      ALLOWED_ORIGIN      = var.allowed_origin
    }
  }

  tags = var.tags
}

resource "aws_cloudwatch_log_group" "main" {
  name              = "/aws/lambda/${aws_lambda_function.main.function_name}"
  retention_in_days = 14
}
