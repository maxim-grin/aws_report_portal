variable "project_name" {
  type        = string
  description = "Short project name used in resource naming"
  default     = "reportportal"
}

variable "environment" {
  type        = string
  description = "Environment name (dev, staging, prod)"
  default     = "dev"
}

variable "region" {
  type        = string
  description = "AWS region"
  default     = "us-east-1"
}

variable "lambda_package_path" {
  type        = string
  description = "Path to the built Lambda deployment package (zip) — built separately from this Terraform"
}

variable "ses_sender_address" {
  type        = string
  description = "Verified SES sender address, e.g. payroll@example.com — must be verified in SES (or the whole domain, if out of the sandbox) before sending will work"
}

variable "client_origin" {
  type        = string
  description = "Origin the client/ test harness is served from — used in API Gateway's native CORS config"
  default     = "http://localhost:5500"
}
