# Report Portal — AWS Infrastructure (Terraform)

A production-realistic AWS infrastructure project provisioned entirely with Terraform. Users authenticate via Amazon Cognito, request a report through a secured API, and receive a time-limited PDF download link by email.

The pattern is intentionally generic, it applies equally to invoices, payroll documents, analytics exports, compliance reports, or any scenario where a user needs an on-demand generated document delivered securely.

## Architecture

### Flowchart

```mermaid
flowchart LR
    User[User]
    Client[Client App<br/>client/]
    Cognito[Cognito<br/>Auth / JWT Issuance]
    APIGW[API Gateway<br/>JWT Authorizer + Native CORS]
    Lambda[Lambda<br/>Generate Report / Render PDF]
    DDB[(DynamoDB<br/>owner_uid + report_id)]
    S3[(S3<br/>PDF + Presigned URL)]
    SES[SES<br/>Send Email]

    User --> Client
    Client -->|1. Sign up / Sign in| Cognito
    Cognito -->|2. ID token| Client
    Client -->|3. POST /reports/generate + JWT| APIGW
    APIGW -->|4. Forward request + claims| Lambda
    Lambda -->|5. GetItem| DDB
    Lambda -->|6. PutObject| S3
    S3 -->|7. Presigned URL| Lambda
    Lambda -->|8. Send email w/ link| SES
    Lambda -.->|Execution Role| DDB
    Lambda -.->|Execution Role| S3
    Lambda -.->|Execution Role| SES

    style DDB fill:#f9f,stroke:#333
```

### Sequence Diagram

```mermaid
sequenceDiagram
    actor U as User
    participant Cl as Client App
    participant Cg as Cognito
    participant A as API Gateway
    participant L as Lambda
    participant D as DynamoDB
    participant S as S3
    participant E as SES

    U->>Cl: Open client app
    Cl->>Cg: Sign up (email/password)
    Cg-->>U: Confirmation code (email)
    U->>Cl: Enter code
    Cl->>Cg: Confirm sign up
    Cl->>Cg: Sign in (InitiateAuth)
    Cg-->>Cl: ID token

    U->>Cl: Enter report_id, click Generate
    Cl->>A: POST /reports/generate (ID token)
    A->>A: Validate JWT (Cognito authorizer)
    A->>L: Forward request + claims

    L->>D: GetItem (owner_uid, report_id)
    D-->>L: Report data

    L->>L: Render PDF
    L->>S: PutObject
    S-->>L: Presigned URL (48h expiry)

    L-->>A: download_url
    A-->>Cl: download_url
    Cl-->>U: Show download link

    U->>Cl: Click "send email"
    Cl->>A: POST /reports/send-report-email (download_url)
    A->>L: Forward request
    L->>E: SendEmail
    E-->>U: Email delivered
```

## Repository structure

```

aws_report_portal/
├── app/ # Lambda function code, deployed separately from infra
│ ├── main.py # Handler: /reports/generate, /reports/send-report-email
│ ├── dynamodb_client.py
│ ├── pdf_builder.py
│ ├── requirements.txt
│ ├── build.sh # Packages main.py + deps into build/lambda.zip
│ ├── .env.example
│ └── scripts/
│     └── seed_dynamodb.py
│
├── client/ # Minimal static test client (raw Cognito API calls, no SDK)
│ ├── index.html
│ ├── app.js
│ ├── config.example.js
│ └── README.md
│
├── environments/dev/
│ ├── main.tf # Composition root: modules, IAM policies
│ ├── variables.tf
│ └── terraform.tfvars.example
│
└── modules/
  ├── cognito/ # User pool — email/password auth
  ├── storage/ # S3 bucket for generated PDFs
  ├── dynamodb/ # Reports table
  ├── identity/ # Lambda execution role
  ├── lambda/ # Report generation + PDF rendering function
  └── apigateway/ # JWT validation + routing in front of Lambda

```

## Key design decisions

**No VPC.** DynamoDB, S3, SES, and Cognito are all reached over public
AWS API endpoints, gated by IAM — Lambda doesn't need to sit inside a VPC
for any of this.

**DynamoDB over a relational database.** Genuinely serverless with no
idle floor, a permanent free tier, and no cluster to manage. The table's
partition key is `owner_uid` (not `report_id`) with `report_id` as the
sort key — a `GetItem` is naturally scoped to `(caller's own uid,
requested report_id)`, so ownership isolation is enforced by the key
schema itself, not just an application-level check after the read.

**CORS is fully declarative.** API Gateway's HTTP API type has a native
`cors_configuration` block — no OPTIONS handling or CORS headers needed
anywhere in the Lambda code.

**Presigned URLs are signed directly** with the Lambda execution role's
own credentials — `s3:GetObject` is the only permission the signing step
needs.

**SES for email**, IAM-gated, no third-party vendor or API key involved.

**IAM policies are centralized** in `environments/dev/main.tf` — every
permission grant for the Lambda execution role lives in one place, each
scoped to a specific resource ARN rather than a project-wide grant, for
a single-file audit trail.

## Security decisions worth noting

- **JWT validation happens entirely at API Gateway.** Lambda reads the
  already-verified claims from `event.requestContext.authorizer.jwt.claims`
  — no re-validation, no trust placed in anything the client sent
  directly.
- **Ownership is enforced by the DynamoDB key schema, not just
  application logic.** A report belonging to someone else looks
  identical to "not found," rather than surfacing a 403 that would
  confirm the ID was valid for a different user.
- **S3 object paths are UUID-namespaced** (`{uid}/{uuid4()}.pdf`) to
  prevent enumeration.
- **Presigned URLs expire after 48 hours.**
- **Sign-up requires email confirmation before first sign-in** — Cognito
  enforces this itself (`auto_verified_attributes = ["email"]`).
  `UserNotConfirmedException` on an unconfirmed account is expected, not
  a bug — see `client/README.md`.
- **SES starts in sandbox mode** — a fresh account can only send to
  verified addresses until production access is requested.

## Cost estimate

For a personal learning deployment, spun up for a few hours at a time and
destroyed when not in use:

| Service                   | Billing model                                                                  | Realistic cost  |
| ------------------------- | ------------------------------------------------------------------------------ | --------------- |
| Lambda                    | Per invocation + GB-second compute (1M requests + 400,000 GB-s free, forever)  | ~$0 (free tier) |
| DynamoDB (on-demand)      | Per request + GB storage (25 GB + 2.5M read/write request units free, forever) | ~$0 (free tier) |
| API Gateway (HTTP API)    | Per million requests (~$1.00/million)                                          | ~$0             |
| S3                        | Per GB + requests                                                              | ~$0–1/month     |
| SES                       | Per 1,000 emails (~$0.10/1,000)                                                | ~$0             |
| Cognito (Essentials tier) | Per monthly active user (10,000 MAU free, forever)                             | ~$0 (free tier) |
| CloudWatch Logs           | Per GB ingested + stored                                                       | ~$0–1/month     |

> Cognito's free tier is genuinely permanent, not a 12-month AWS Free
> Tier allowance like S3 or EC2 — it doesn't expire and isn't something
> to set a billing alarm for. The one thing actually worth watching:
> Cognito moved to tiered pricing (Lite/Essentials/Plus) in late 2024;
> this Terraform doesn't set a tier explicitly, so new user pools default
> to Essentials, which is the tier this table assumes.
>
> As with the other services here, billing is per-request or per-unit,
> not a flat monthly charge — running this for a weekend costs cents, not
> dollars. Always `terraform destroy` when done with a session; the
> DynamoDB state-lock table and CloudWatch log retention are the only
> per-hour-adjacent costs if left running indefinitely, and both are
> trivial at this scale.

## Testing the flow

1. Build the Lambda package: `cd app && ./build.sh` (produces `build/lambda.zip`).
2. Deploy the Terraform, pointing `lambda_package_path` at that zip.
3. Serve `client/` locally (see `client/README.md`), sign up, and confirm the emailed code.
4. Seed one report using that user's Cognito `sub`: `python app/scripts/seed_dynamodb.py --table <table-name> --owner-uid <sub>`.
5. Sign in through `client/`, paste the seeded `report_id`, and click **generate**.
6. Click **send email** — verify the recipient address in SES first if this is a fresh sandbox account.

## What's not in this Terraform

- **The Lambda deployment package itself** — `app/build.sh` produces
  `build/lambda.zip`, which `lambda_package_path` points at; not built
  by Terraform.
- **SES production access / domain verification** — done outside
  Terraform via an AWS Support request.

## Getting started

```bash
cd environments/dev
cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars with your region, SES sender address, etc.

cp backend.hcl.example backend.hcl
# edit backend.hcl with your actual bucket/table names

terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

Requires an S3 bucket and DynamoDB lock table for remote state, created manually first:

```bash
aws s3 mb s3://yourproject-tfstate --region us-east-1
aws dynamodb create-table \
  --table-name yourproject-tfstate-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST
```

`backend.hcl` must stay in `.gitignore`, alongside `terraform.tfvars`. The backend block in `main.tf` intentionally has no bucket name in it, since Terraform backend blocks can't reference variables at all.
