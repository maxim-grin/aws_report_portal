variable "prefix" {
  type        = string
  description = "Naming prefix, e.g. project-environment"
}

variable "role_arn" {
  type        = string
  description = "IAM role ARN this Lambda executes as"
}

variable "lambda_package_path" {
  type        = string
  description = "Path to the built deployment package (zip) — built separately from this Terraform, e.g. by `make package` in app/"
}

variable "reports_table_name" {
  type        = string
  description = "DynamoDB table name for report data"
}

variable "reports_bucket_name" {
  type        = string
  description = "S3 bucket name for generated PDFs"
}

variable "ses_sender_address" {
  type        = string
  description = "Verified SES sender address, e.g. payroll@example.com"
}

variable "allowed_origin" {
  type        = string
  description = "CORS origin — note this is redundant with API Gateway's own cors_configuration, kept here too since Lambda may still want to echo it in response headers for non-proxy edge cases"
  default     = "http://localhost:5500"
}

variable "tags" {
  type    = map(string)
  default = {}
}
