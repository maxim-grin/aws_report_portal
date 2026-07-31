"""
DynamoDB access helpers. The table's partition key is owner_uid and the
sort key is report_id — see the design discussion in the README: a
GetItem is naturally scoped to (caller's own uid, requested report_id),
so ownership isolation is enforced by the key schema itself, not just an
application-level check after the read.
"""

import os
from decimal import Decimal

import boto3

_table = None


def get_table():
    global _table
    if _table is None:
        _table = boto3.resource("dynamodb").Table(os.environ["REPORTS_TABLE_NAME"])
    return _table


def get_report(owner_uid: str, report_id: str) -> dict | None:
    response = get_table().get_item(Key={"owner_uid": owner_uid, "report_id": report_id})
    item = response.get("Item")
    if item is None:
        return None
    return _decimals_to_float(item)


def update_report_status(owner_uid: str, report_id: str, status: str) -> None:
    get_table().update_item(
        Key={"owner_uid": owner_uid, "report_id": report_id},
        UpdateExpression="SET #s = :status",
        ExpressionAttributeNames={"#s": "status"},
        ExpressionAttributeValues={":status": status},
    )


def _decimals_to_float(obj):
    """DynamoDB returns numeric fields as Decimal — convert them back to
    plain floats for anything downstream that isn't itself DynamoDB
    (PDF rendering, JSON responses)."""
    if isinstance(obj, list):
        return [_decimals_to_float(v) for v in obj]
    if isinstance(obj, dict):
        return {k: _decimals_to_float(v) for k, v in obj.items()}
    if isinstance(obj, Decimal):
        return float(obj)
    return obj
