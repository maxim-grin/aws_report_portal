# Report Portal — Client (AWS, minimal)

A static HTML/JS test client for exercising the full flow: Cognito
(email/password) → ID token → API Gateway → Lambda → DynamoDB + presigned
S3 URL → SES email. No build step, no SDK at all — just plain `fetch`
calls to Cognito's JSON API, since `SignUp`/`InitiateAuth`/`ConfirmSignUp`
are designed for unauthenticated public clients.

This is a test harness, not a production frontend.

## Files

```
client/
├── index.html          # UI: sign up/in, confirm email, generate report, send email, request log
├── app.js               # Raw Cognito API calls + fetch calls to API Gateway
├── config.example.js    # Copy to config.js and fill in your values
└── README.md            # This file
```

## 1. Configure the client

```bash
cd client
cp config.example.js config.js
```

Edit `config.js`:

| Field               | Value                                                                                                 |
| ------------------- | ----------------------------------------------------------------------------------------------------- |
| `region`            | Your AWS region, e.g. `us-east-1`                                                                     |
| `userPoolClientId`  | `module.cognito.user_pool_client_id` output from the Terraform                                        |
| `apiGatewayBaseUrl` | `module.apigateway.api_endpoint` output, e.g. `https://abc123xyz.execute-api.us-east-1.amazonaws.com` |

No client secret is involved anywhere, the Cognito app client was created with `generate_secret = false`
specifically because a secret can't be kept safe in browser JS. `userPoolClientId` is meant to be public.

## 2. The confirmation-code step — this is real, not optional

Cognito requires a **confirmation code** before a new account can sign in, since the user pool has `auto_verified_attributes = ["email"]`.
The flow is:

1. Sign up with email + password.
2. Cognito emails a numeric code.
3. Enter that code in the **Confirm email** panel that appears.
4. The client automatically signs in right after a successful
   confirmation.

Skipping this and trying to sign in directly after signup will fail with
`UserNotConfirmedException` — that's expected, not a bug.

## 3. SES sandbox — matters for step 5 below, not for auth

A fresh AWS account's SES is in **sandbox mode**: it can only send _to_
addresses that have themselves been verified in SES, regardless of who's
signing in via Cognito. If `/reports/send-report-email` fails, this is
the first thing to check — verify the recipient address in the SES
console, or request production access (a manual AWS Support request, not
something this Terraform can flip on).

## 4. Serve it locally

```bash
npx serve . -l 5500
# or
python3 -m http.server 5500
```

Then open `http://localhost:5500`. No redirect URI to register anywhere
— this flow never leaves the page.

## 5. Use it

1. **Sign up**, confirm the emailed code, then you're signed in
   automatically.
2. Paste a `report_id` (the DynamoDB sort-key value from
   `app/scripts/seed_dynamodb.py`'s output) and click
   **POST /reports/generate**.
3. The returned `download_url` appears as a link — click to confirm the
   PDF renders.
4. Click **POST /reports/send-report-email** — see the SES sandbox note
   above if this fails.
5. The **Request log** panel shows raw request/response for each API
   Gateway call.

## Notes

- The ID token is held only in a JS variable (`idToken`), not any browser
  storage (a page refresh loses the session entirely; there's no "remember me").
- Cognito ID tokens expire after **1 hour** by default. This client
  doesn't implement refresh-token renewal — sign in again once a token
  expires. A production client would use the `RefreshToken` from
  `InitiateAuth`'s response to silently renew instead.
- CORS needed **zero** client-side or app-side workaround — API
  Gateway's `cors_configuration` block in Terraform handles it entirely.
