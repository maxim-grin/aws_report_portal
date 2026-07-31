"""
Seeds one sample report item, owned by a given Cognito user's sub (uid) —
the DynamoDB equivalent of seed.sql / seed_firestore.py.

Usage:
    python seed_dynamodb.py --table reportportal-dev-reports --owner-uid <sub>

The owner UID must be a real Cognito user's `sub` claim — sign up once
through client/ first, then grab it from the Cognito console (User pools
→ Users → the user's "sub" attribute) or `aws cognito-idp admin-get-user`.
"""

import argparse
import datetime
import uuid
from decimal import Decimal

import boto3


def seed(table_name: str, owner_uid: str) -> str:
    table = boto3.resource("dynamodb").Table(table_name)

    line_items = [
        {"description": "Base salary", "amount": Decimal("4200.00")},
        {"description": "Overtime", "amount": Decimal("150.00")},
        {"description": "Federal tax withholding", "amount": Decimal("-650.00")},
        {"description": "State tax withholding", "amount": Decimal("-210.00")},
        {"description": "401(k) contribution", "amount": Decimal("-300.00")},
    ]
    gross_total = sum(item["amount"] for item in line_items)
    report_id = str(uuid.uuid4())

    table.put_item(
        Item={
            "owner_uid": owner_uid,
            "report_id": report_id,
            "period_start": "2026-07-01",
            "period_end": "2026-07-31",
            "status": "pending",
            "created_at": datetime.datetime.utcnow().isoformat() + "Z",
            "line_items": line_items,
            "gross_total": gross_total,
        }
    )

    return report_id


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--table", required=True, help="DynamoDB table name")
    parser.add_argument("--owner-uid", required=True, help="Cognito user's sub claim")
    args = parser.parse_args()

    report_id = seed(args.table, args.owner_uid)
    print(f"Seeded report {report_id} for owner {args.owner_uid}")
    print("Use this as the report_id in client/ to test /reports/generate")
