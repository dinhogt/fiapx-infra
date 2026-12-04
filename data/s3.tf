# B7 / ADR-005 — bucket de vídeos privado, SSE, SecureTransport, lifecycle.

resource "aws_s3_bucket" "videos" {
  bucket = "fiapx-${var.environment}-videos-${local.account_id}"
  tags   = merge(local.tags, { Name = "fiapx-${var.environment}-videos" })
}

resource "aws_s3_bucket_public_access_block" "videos" {
  bucket = aws_s3_bucket.videos.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "videos" {
  bucket = aws_s3_bucket.videos.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Versionamento desligado (B7): omitir aws_s3_bucket_versioning = default Disabled.

resource "aws_s3_bucket_lifecycle_configuration" "videos" {
  bucket = aws_s3_bucket.videos.id

  rule {
    id     = "raw-expire-1d"
    status = "Enabled"

    filter {
      prefix = "raw/"
    }

    expiration {
      days = 1
    }
  }

  rule {
    id     = "output-expire-7d"
    status = "Enabled"

    filter {
      prefix = "output/"
    }

    expiration {
      days = 7
    }
  }

  rule {
    id     = "abort-multipart-1d"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

data "aws_iam_policy_document" "videos_secure_transport" {
  statement {
    sid    = "DenyInsecureTransport"
    effect = "Deny"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.videos.arn,
      "${aws_s3_bucket.videos.arn}/*",
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "videos" {
  bucket = aws_s3_bucket.videos.id
  policy = data.aws_iam_policy_document.videos_secure_transport.json

  depends_on = [aws_s3_bucket_public_access_block.videos]
}
