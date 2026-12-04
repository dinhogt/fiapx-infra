# B8 — filas + DLQs + tópicos SNS com filter policies.

locals {
  queues = {
    video-process = {
      visibility  = 120
      max_receive = 3
      retention   = 345600 # 4 dias
    }
    video-status-updates = {
      visibility  = 30
      max_receive = 5
      retention   = 345600
    }
    notifications = {
      visibility  = 30
      max_receive = 5
      retention   = 345600
    }
    user-contacts = {
      visibility  = 30
      max_receive = 5
      retention   = 345600
    }
  }
}

resource "aws_sqs_queue" "dlq" {
  for_each = local.queues

  name                      = "fiapx-${var.environment}-${each.key}-dlq"
  message_retention_seconds = 1209600 # 14 dias
  sqs_managed_sse_enabled   = true
  tags                      = merge(local.tags, { Purpose = "dlq", Queue = each.key })
}

resource "aws_sqs_queue" "this" {
  for_each = local.queues

  name                       = "fiapx-${var.environment}-${each.key}"
  message_retention_seconds  = each.value.retention
  visibility_timeout_seconds = each.value.visibility
  receive_wait_time_seconds  = 20
  sqs_managed_sse_enabled    = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq[each.key].arn
    maxReceiveCount     = each.value.max_receive
  })

  tags = merge(local.tags, { Purpose = "queue", Queue = each.key })
}

resource "aws_sqs_queue_redrive_allow_policy" "dlq" {
  for_each = local.queues

  queue_url = aws_sqs_queue.dlq[each.key].id
  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [aws_sqs_queue.this[each.key].arn]
  })
}

resource "aws_sns_topic" "video_events" {
  name              = "fiapx-${var.environment}-video-events"
  kms_master_key_id = "alias/aws/sns"
  tags              = merge(local.tags, { Purpose = "video-events" })
}

resource "aws_sns_topic" "user_events" {
  name              = "fiapx-${var.environment}-user-events"
  kms_master_key_id = "alias/aws/sns"
  tags              = merge(local.tags, { Purpose = "user-events" })
}

# Uma policy por fila (Deny insecure + Allow SNS quando aplicável).
data "aws_iam_policy_document" "queue" {
  for_each = local.queues

  dynamic "statement" {
    for_each = contains(["video-status-updates", "notifications"], each.key) ? [1] : (
      each.key == "user-contacts" ? [1] : []
    )
    content {
      sid     = "AllowSNS"
      effect  = "Allow"
      actions = ["sqs:SendMessage"]
      principals {
        type        = "Service"
        identifiers = ["sns.amazonaws.com"]
      }
      resources = [aws_sqs_queue.this[each.key].arn]
      condition {
        test     = "ArnEquals"
        variable = "aws:SourceArn"
        values = [
          each.key == "user-contacts" ? aws_sns_topic.user_events.arn : aws_sns_topic.video_events.arn
        ]
      }
    }
  }

  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["sqs:*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    resources = [aws_sqs_queue.this[each.key].arn]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_sqs_queue_policy" "this" {
  for_each = local.queues

  queue_url = aws_sqs_queue.this[each.key].id
  policy    = data.aws_iam_policy_document.queue[each.key].json
}

resource "aws_sns_topic_subscription" "video_status" {
  topic_arn            = aws_sns_topic.video_events.arn
  protocol             = "sqs"
  endpoint             = aws_sqs_queue.this["video-status-updates"].arn
  raw_message_delivery = true

  depends_on = [aws_sqs_queue_policy.this]
}

resource "aws_sns_topic_subscription" "video_failed_notifications" {
  topic_arn            = aws_sns_topic.video_events.arn
  protocol             = "sqs"
  endpoint             = aws_sqs_queue.this["notifications"].arn
  raw_message_delivery = true

  filter_policy_scope = "MessageAttributes"
  filter_policy = jsonencode({
    type = ["video.failed"]
  })

  depends_on = [aws_sqs_queue_policy.this]
}

resource "aws_sns_topic_subscription" "user_registered_contacts" {
  topic_arn            = aws_sns_topic.user_events.arn
  protocol             = "sqs"
  endpoint             = aws_sqs_queue.this["user-contacts"].arn
  raw_message_delivery = true

  filter_policy_scope = "MessageAttributes"
  filter_policy = jsonencode({
    type = ["user.registered"]
  })

  depends_on = [aws_sqs_queue_policy.this]
}
