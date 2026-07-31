resource "random_id" "bucket_suffix" {
  byte_length = 3
}

resource "aws_s3_bucket" "reports" {
  bucket        = "${var.prefix}-reports-${random_id.bucket_suffix.hex}"
  force_destroy = true # convenient for a spin-up/destroy-per-session project

  tags = var.tags
}

# Blocks any public access at the account/bucket level.
# Presigned URLs still work fine; this only blocks anonymous public access.
resource "aws_s3_bucket_public_access_block" "reports" {
  bucket = aws_s3_bucket.reports.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "reports" {
  bucket = aws_s3_bucket.reports.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Belt-and-suspenders cleanup — NOT the presigned URL's actual expiry mechanism.
# That's set at generation time in application code (boto3's ExpiresIn parameter).
resource "aws_s3_bucket_lifecycle_configuration" "reports" {
  bucket = aws_s3_bucket.reports.id

  rule {
    id     = "expire-old-reports"
    status = "Enabled"

    filter {}

    expiration {
      days = 7
    }
  }
}
