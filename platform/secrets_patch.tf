# Atualiza secrets do data/ com ARNs/URLs reais de filas, tópicos e issuer do gateway.
# Lê a versão atual (senhas) e republica com merge — sem recriar senhas.

data "aws_secretsmanager_secret_version" "auth" {
  secret_id = local.secret_arns.auth
}

data "aws_secretsmanager_secret_version" "video" {
  secret_id = local.secret_arns.video
}

data "aws_secretsmanager_secret_version" "worker" {
  secret_id = local.secret_arns.worker
}

data "aws_secretsmanager_secret_version" "notification" {
  secret_id = local.secret_arns.notification
}

locals {
  messaging_env = {
    USER_EVENTS_TOPIC_ARN   = aws_sns_topic.user_events.arn
    VIDEO_EVENTS_TOPIC_ARN  = aws_sns_topic.video_events.arn
    VIDEO_PROCESS_QUEUE_URL = aws_sqs_queue.this["video-process"].url
    VIDEO_STATUS_QUEUE_URL  = aws_sqs_queue.this["video-status-updates"].url
    NOTIFICATIONS_QUEUE_URL = aws_sqs_queue.this["notifications"].url
    USER_CONTACTS_QUEUE_URL = aws_sqs_queue.this["user-contacts"].url
    JWT_ISSUER              = local.api_endpoint
    JWKS_URL                = "${local.api_endpoint}/.well-known/jwks.json"
    S3_BUCKET               = local.videos_bucket_name
  }

  auth_merged = merge(
    jsondecode(data.aws_secretsmanager_secret_version.auth.secret_string),
    local.messaging_env,
  )
  video_merged = merge(
    jsondecode(data.aws_secretsmanager_secret_version.video.secret_string),
    local.messaging_env,
  )
  worker_merged = merge(
    jsondecode(data.aws_secretsmanager_secret_version.worker.secret_string),
    local.messaging_env,
    { VIDEO_PROCESS_DLQ_URL = aws_sqs_queue.dlq["video-process"].url },
  )
  notification_merged = merge(
    jsondecode(data.aws_secretsmanager_secret_version.notification.secret_string),
    local.messaging_env,
    { EMAIL_FROM = var.ses_from_email },
  )
}

resource "aws_secretsmanager_secret_version" "auth_platform" {
  secret_id     = local.secret_arns.auth
  secret_string = jsonencode(local.auth_merged)
}

resource "aws_secretsmanager_secret_version" "video_platform" {
  secret_id     = local.secret_arns.video
  secret_string = jsonencode(local.video_merged)
}

resource "aws_secretsmanager_secret_version" "worker_platform" {
  secret_id     = local.secret_arns.worker
  secret_string = jsonencode(local.worker_merged)
}

resource "aws_secretsmanager_secret_version" "notification_platform" {
  secret_id     = local.secret_arns.notification
  secret_string = jsonencode(local.notification_merged)
}
