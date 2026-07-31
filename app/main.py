"""
Lambda handler behind API Gateway's two routes:
  POST /reports/generate
  POST /reports/send-report-email

JWT validation and CORS are both handled entirely by API Gateway before this code ever runs
(API Gateway's HTTP API type applies its cors_configuration to every response automatically,
and the JWT authorizer rejects invalid/missing tokens before Lambda is invoked at all).
"""

import json
import os
import uuid
from datetime import timedelta

import boto3

import app.dynamodb_client as dynamodb_client
from app.pdf_builder import build_report_pdf

REPORTS_BUCKET_NAME = os.environ["REPORTS_BUCKET_NAME"]
SES_SENDER_ADDRESS = os.environ["SES_SENDER_ADDRESS"]
USER_POOL_ID = os.environ.get("COGNITO_USER_POOL_ID")  # set below alongside other env vars

s3 = boto3.client("s3")
ses = boto3.client("ses")
cognito_idp = boto3.client("cognito-idp")


def _response(status_code: int, body: dict):
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def _get_claims(event: dict) -> dict:
    """
    API Gateway's JWT authorizer (HTTP API v2) forwards the decoded,
    already-verified claims here. No re-verification needed;
    API Gateway rejected the request already if the token was invalid.
    """
    return event.get("requestContext", {}).get("authorizer", {}).get("jwt", {}).get("claims", {})


def _get_user_email(uid: str, claims: dict) -> str:
    """
    ID tokens usually include the email claim directly. Falls back to a
    Cognito lookup (AdminGetUser) for flows where it's missing:
    don't trust anything client-supplied for this, use the source of truth.
    """
    if claims.get("email"):
        return claims["email"]

    response = cognito_idp.admin_get_user(UserPoolId=USER_POOL_ID, Username=uid)
    for attr in response.get("UserAttributes", []):
        if attr["Name"] == "email":
            return attr["Value"]
    raise RuntimeError(f"Could not resolve email for user {uid}")


def generate_report(uid: str, body: dict):
    report_id = body.get("report_id")
    if not report_id:
        return _response(400, {"error": "report_id is required"})

    report = dynamodb_client.get_report(uid, report_id)
    if report is None:
        # Note: this also covers "exists, but belongs to someone else" —
        # the composite key means that case simply looks identical to
        # "doesn't exist" from this caller's perspective. That's a feature,
        # not an ambiguity to fix: it avoids confirming the report_id is
        # valid for a different user.
        return _response(404, {"error": "report not found"})

    pdf_bytes = build_report_pdf(report)

    # UUID-namespaced path prevents enumeration.
    object_key = f"{uid}/{uuid.uuid4()}.pdf"
    s3.put_object(Bucket=REPORTS_BUCKET_NAME, Key=object_key, Body=pdf_bytes, ContentType="application/pdf")

    # Signed directly with this Lambda's own execution-role credentials.
    download_url = s3.generate_presigned_url(
        "get_object",
        Params={"Bucket": REPORTS_BUCKET_NAME, "Key": object_key},
        ExpiresIn=int(timedelta(hours=48).total_seconds()),
    )

    dynamodb_client.update_report_status(uid, report_id, "generated")

    return _response(200, {"download_url": download_url})


def send_report_email(uid: str, body: dict, claims: dict):
    download_url = body.get("download_url")
    if not download_url:
        return _response(400, {"error": "download_url is required"})

    recipient = _get_user_email(uid, claims)

    ses.send_email(
        Source=SES_SENDER_ADDRESS,
        Destination={"ToAddresses": [recipient]},
        Message={
            "Subject": {"Data": "Your paystub is ready"},
            "Body": {"Text": {"Data": f"Your paystub is ready: {download_url}"}},
        },
    )

    return _response(200, {"status": "sent"})


def handler(event, context):
    claims = _get_claims(event)
    uid = claims.get("sub")
    if not uid:
        return _response(401, {"error": "unauthenticated"})

    body = json.loads(event.get("body") or "{}")
    method = event.get("requestContext", {}).get("http", {}).get("method")
    path = event.get("rawPath")

    if method == "POST" and path == "/reports/generate":
        return generate_report(uid, body)

    if method == "POST" and path == "/reports/send-report-email":
        return send_report_email(uid, body, claims)

    return _response(404, {"error": "not found"})
