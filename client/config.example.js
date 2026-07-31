// Copy this file to config.js and fill in your values.
// config.js is gitignored — mainly for per-environment config, though
// note none of these values are secrets: userPoolClientId is meant to be
// public client-side (there's no client secret at all, by design — see
// README). Actual access control happens via Cognito's own auth checks
// plus the API Gateway JWT authorizer plus IAM.

window.CLIENT_CONFIG = {
  region: "us-east-1",

  // module.cognito.user_pool_client_id output from the Terraform
  userPoolClientId: "<your-cognito-app-client-id>",

  // module.apigateway.api_endpoint output from the Terraform, e.g.
  // https://abc123xyz.execute-api.us-east-1.amazonaws.com
  apiGatewayBaseUrl: "https://<your-api-id>.execute-api.<region>.amazonaws.com",
};
