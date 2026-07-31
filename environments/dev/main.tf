terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.60"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Remote state — an S3 bucket + DynamoDB lock table created manually
  # before first `terraform init`: state needs a stable home outside the
  # config it manages. S3 alone doesn't provide locking, so the DynamoDB
  # table exists purely to hold that. Backend blocks can't reference
  # variables (Terraform needs to know where state lives before it's
  # loaded any .tf files or variables), so the actual bucket/table names
  # live in a separate, gitignored backend.hcl file instead — see
  # backend.hcl.example.
  backend "s3" {}
}

provider "aws" {
  region = var.region
}

data "aws_caller_identity" "current" {}

locals {
  prefix = "${var.project_name}-${var.environment}"

  common_tags = {
    project     = var.project_name
    environment = var.environment
    managed_by  = "terraform"
  }
}

# ---------------------------------------------------------------------------
# Modules
# ---------------------------------------------------------------------------
module "cognito" {
  source = "../../modules/cognito"

  prefix = local.prefix
  tags   = local.common_tags
}

module "storage" {
  source = "../../modules/storage"

  prefix = local.prefix
  tags   = local.common_tags
}

module "dynamodb" {
  source = "../../modules/dynamodb"

  prefix = local.prefix
  tags   = local.common_tags
}

module "identity" {
  source = "../../modules/identity"

  prefix = local.prefix
  tags   = local.common_tags
}

module "lambda" {
  source = "../../modules/lambda"

  prefix               = local.prefix
  role_arn             = module.identity.role_arn
  lambda_package_path  = var.lambda_package_path
  reports_table_name    = module.dynamodb.table_name
  reports_bucket_name   = module.storage.bucket_name
  ses_sender_address    = var.ses_sender_address
  cognito_user_pool_id  = module.cognito.user_pool_id
  allowed_origin        = var.client_origin
  tags                  = local.common_tags

  depends_on = [
    aws_iam_role_policy.lambda_dynamodb_access,
    aws_iam_role_policy.lambda_s3_access,
    aws_iam_role_policy.lambda_ses_access,
  ]
}

module "apigateway" {
  source = "../../modules/apigateway"

  prefix                = local.prefix
  cognito_issuer        = module.cognito.issuer
  cognito_client_id     = module.cognito.user_pool_client_id
  lambda_invoke_arn     = module.lambda.invoke_arn
  lambda_function_name  = module.lambda.function_name
  allowed_origin        = var.client_origin
  tags                  = local.common_tags
}

# ---------------------------------------------------------------------------
# IAM policies — centralized here. Each policy is scoped to one resource's ARN, not a project-wide grant.
# ---------------------------------------------------------------------------

resource "aws_iam_role_policy" "lambda_dynamodb_access" {
  name = "${local.prefix}-lambda-dynamodb"
  role = module.identity.role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["dynamodb:GetItem", "dynamodb:PutItem", "dynamodb:UpdateItem", "dynamodb:Query"]
      Resource = module.dynamodb.table_arn
    }]
  })
}

resource "aws_iam_role_policy" "lambda_s3_access" {
  name = "${local.prefix}-lambda-s3"
  role = module.identity.role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:PutObject", "s3:GetObject"]
      Resource = "${module.storage.bucket_arn}/*"
    }]
  })
}

# boto3's generate_presigned_url signs with the Lambda's own execution-role credentials directly (SigV4),
# so s3:GetObject above is the only permission the signing step actually requires.
resource "aws_iam_role_policy" "lambda_ses_access" {
  name = "${local.prefix}-lambda-ses"
  role = module.identity.role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["ses:SendEmail", "ses:SendRawEmail"]
      Resource = "*" # SES doesn't support resource-level ARNs for SendEmail the way S3/DynamoDB do
    }]
  })
}

# Lambda also needs to look up the caller's email via Cognito
# since the JWT claims may not always include it depending on flow.
resource "aws_iam_role_policy" "lambda_cognito_access" {
  name = "${local.prefix}-lambda-cognito"
  role = module.identity.role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["cognito-idp:AdminGetUser"]
      Resource = "arn:aws:cognito-idp:${var.region}:${data.aws_caller_identity.current.account_id}:userpool/${module.cognito.user_pool_id}"
    }]
  })
}
