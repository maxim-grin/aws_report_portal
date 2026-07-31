variable "prefix" {
  type        = string
  description = "Naming prefix, e.g. project-environment"
}

variable "cognito_issuer" {
  type        = string
  description = "Cognito User Pool issuer URL, from modules/cognito"
}

variable "cognito_client_id" {
  type        = string
  description = "Cognito User Pool client ID — used as the expected JWT audience"
}

variable "lambda_invoke_arn" {
  type        = string
  description = "Lambda function's invoke ARN, from modules/lambda"
}

variable "lambda_function_name" {
  type        = string
  description = "Lambda function name — needed for the invoke permission, separate from the ARN"
}

variable "allowed_origin" {
  type        = string
  default     = "http://localhost:5500"
  description = "CORS origin allowed to call this API"
}

variable "tags" {
  type    = map(string)
  default = {}
}
