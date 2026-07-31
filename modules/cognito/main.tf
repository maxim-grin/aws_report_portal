resource "aws_cognito_user_pool" "main" {
  name = "${var.prefix}-users"

  # Sign in by email, not a separate username: standalone email/password, no external identity provider".
  username_attributes     = ["email"]
  auto_verified_attributes = ["email"]

  password_policy {
    minimum_length    = 8
    require_lowercase = true
    require_numbers   = true
    require_symbols   = false
    require_uppercase = true
  }

  account_recovery_setting {
    recovery_mechanism {
      name     = "verified_email"
      priority = 1
    }
  }

  tags = var.tags
}

# Public SPA client — no secret. A confidential client (with a secret)
# would be wrong here since the secret can't be kept safe in browser JS,
# same reasoning as any OAuth public-client setup.
resource "aws_cognito_user_pool_client" "web" {
  name         = "${var.prefix}-web-client"
  user_pool_id = aws_cognito_user_pool.main.id

  generate_secret = false

  explicit_auth_flows = [
    "ALLOW_USER_PASSWORD_AUTH",
    "ALLOW_REFRESH_TOKEN_AUTH",
  ]
}
