# Partition key is owner_uid, not report_id — a GetItem is naturally
# scoped to (caller's own uid, requested report_id). There's no way to
# even query for someone else's report; isolation is enforced by the key
# schema, not just by an application-level check after the fact.
resource "aws_dynamodb_table" "reports" {
  name         = "${var.prefix}-reports"
  billing_mode = "PAY_PER_REQUEST" # no capacity planning, genuinely pay-per-request

  hash_key  = "owner_uid"
  range_key = "report_id"

  attribute {
    name = "owner_uid"
    type = "S"
  }

  attribute {
    name = "report_id"
    type = "S"
  }

  tags = var.tags
}
