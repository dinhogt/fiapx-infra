# B8 / B14 — senhas de serviço, Redis AUTH e chave JWT RS256 no Secrets Manager.
# ARNs de filas/tópicos e issuer do gateway entram no platform/ (ou update posterior).

resource "random_password" "svc" {
  for_each = toset(["auth_svc", "video_svc", "notification_svc"])

  length  = 32
  special = false
}

resource "tls_private_key" "jwt" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

locals {
  db_host = aws_db_instance.this.address
  db_port = tostring(aws_db_instance.this.port)

  redis_primary = aws_elasticache_replication_group.this.primary_endpoint_address
  redis_url = format(
    "rediss://:%s@%s:6379",
    random_password.redis_auth.result,
    local.redis_primary,
  )

  database_url = {
    auth = format(
      "postgresql://auth_svc:%s@%s:%s/%s?schema=auth&connection_limit=5&sslmode=verify-full&sslrootcert=/etc/ssl/rds/global-bundle.pem",
      random_password.svc["auth_svc"].result,
      local.db_host,
      local.db_port,
      var.db_name,
    )
    video = format(
      "postgresql://video_svc:%s@%s:%s/%s?schema=video&connection_limit=5&sslmode=verify-full&sslrootcert=/etc/ssl/rds/global-bundle.pem",
      random_password.svc["video_svc"].result,
      local.db_host,
      local.db_port,
      var.db_name,
    )
    notification = format(
      "postgresql://notification_svc:%s@%s:%s/%s?schema=notification&connection_limit=3&sslmode=verify-full&sslrootcert=/etc/ssl/rds/global-bundle.pem",
      random_password.svc["notification_svc"].result,
      local.db_host,
      local.db_port,
      var.db_name,
    )
  }

  # Placeholders preenchidos/atualizados pelo root platform/ ou CD.
  messaging_placeholders = {
    USER_EVENTS_TOPIC_ARN   = "REPLACE_AFTER_PLATFORM"
    VIDEO_EVENTS_TOPIC_ARN  = "REPLACE_AFTER_PLATFORM"
    VIDEO_PROCESS_QUEUE_URL = "REPLACE_AFTER_PLATFORM"
    VIDEO_STATUS_QUEUE_URL  = "REPLACE_AFTER_PLATFORM"
    NOTIFICATIONS_QUEUE_URL = "REPLACE_AFTER_PLATFORM"
    USER_CONTACTS_QUEUE_URL = "REPLACE_AFTER_PLATFORM"
    JWT_ISSUER              = "REPLACE_AFTER_PLATFORM"
    JWKS_URL                = "REPLACE_AFTER_PLATFORM"
  }
}

resource "aws_secretsmanager_secret" "redis" {
  name                    = "fiapx/${var.environment}/redis"
  description             = "ElastiCache AUTH token + REDIS_URL"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "redis" {
  secret_id = aws_secretsmanager_secret.redis.id
  secret_string = jsonencode({
    AUTH_TOKEN = random_password.redis_auth.result
    REDIS_URL  = local.redis_url
  })
}

resource "aws_secretsmanager_secret" "jwt" {
  name                    = "fiapx/${var.environment}/jwt-signing-key"
  description             = "RS256 private key PEM + kid (auth only)"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "jwt" {
  secret_id = aws_secretsmanager_secret.jwt.id
  secret_string = jsonencode({
    JWT_PRIVATE_KEY_PEM = tls_private_key.jwt.private_key_pem
    JWT_PUBLIC_KEY_PEM  = tls_private_key.jwt.public_key_pem
    JWT_KID             = var.jwt_kid
  })
}

resource "aws_secretsmanager_secret" "db_init" {
  name                    = "fiapx/${var.environment}/db-init"
  description             = "Senhas dos roles para Job db-init (S-06)"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "db_init" {
  secret_id = aws_secretsmanager_secret.db_init.id
  secret_string = jsonencode({
    AUTH_DB_PASSWORD         = random_password.svc["auth_svc"].result
    VIDEO_DB_PASSWORD        = random_password.svc["video_svc"].result
    NOTIFICATION_DB_PASSWORD = random_password.svc["notification_svc"].result
  })
}

resource "aws_secretsmanager_secret" "auth" {
  name                    = "fiapx/${var.environment}/auth-service"
  description             = "Env do auth-service (CD → K8s Secret)"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "auth" {
  secret_id = aws_secretsmanager_secret.auth.id
  secret_string = jsonencode(merge(local.messaging_placeholders, {
    NODE_ENV                    = "production"
    APP_ENV                     = var.environment
    PORT                        = "3000"
    LOG_LEVEL                   = "info"
    DATABASE_URL                = local.database_url.auth
    REDIS_URL                   = local.redis_url
    AWS_REGION                  = var.aws_region
    OTEL_SERVICE_NAME           = "auth-service"
    JWT_AUDIENCE                = "fiapx-api"
    JWT_PRIVATE_KEY_PEM         = tls_private_key.jwt.private_key_pem
    JWT_KID                     = var.jwt_kid
    ACCESS_TTL                  = "900"
    REFRESH_IDLE_TTL            = "3600"
    SESSION_ABSOLUTE_TTL        = "28800"
    TRUST_GATEWAY_IP            = "true"
    OTEL_EXPORTER_OTLP_ENDPOINT = "http://alloy.observability.svc:4318"
  }))
}

resource "aws_secretsmanager_secret" "video" {
  name                    = "fiapx/${var.environment}/video-service"
  description             = "Env do video-service"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "video" {
  secret_id = aws_secretsmanager_secret.video.id
  secret_string = jsonencode(merge(local.messaging_placeholders, {
    NODE_ENV                    = "production"
    APP_ENV                     = var.environment
    PORT                        = "3000"
    LOG_LEVEL                   = "info"
    DATABASE_URL                = local.database_url.video
    REDIS_URL                   = local.redis_url
    AWS_REGION                  = var.aws_region
    S3_BUCKET                   = aws_s3_bucket.videos.bucket
    OTEL_SERVICE_NAME           = "video-service"
    JWT_AUDIENCE                = "fiapx-api"
    TRUST_GATEWAY_IP            = "true"
    OTEL_EXPORTER_OTLP_ENDPOINT = "http://alloy.observability.svc:4318"
  }))
}

resource "aws_secretsmanager_secret" "worker" {
  name                    = "fiapx/${var.environment}/video-worker"
  description             = "Env do video-worker (sem banco)"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "worker" {
  secret_id = aws_secretsmanager_secret.worker.id
  secret_string = jsonencode(merge(local.messaging_placeholders, {
    NODE_ENV                    = "production"
    APP_ENV                     = var.environment
    PORT                        = "3000"
    LOG_LEVEL                   = "info"
    AWS_REGION                  = var.aws_region
    S3_BUCKET                   = aws_s3_bucket.videos.bucket
    WORKER_CONCURRENCY          = "1"
    MAX_FRAMES                  = "3600"
    PROCESS_TIMEOUT_MS          = "900000"
    OTEL_SERVICE_NAME           = "video-worker"
    OTEL_EXPORTER_OTLP_ENDPOINT = "http://alloy.observability.svc:4318"
  }))
}

resource "aws_secretsmanager_secret" "notification" {
  name                    = "fiapx/${var.environment}/notification-service"
  description             = "Env do notification-service"
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "notification" {
  secret_id = aws_secretsmanager_secret.notification.id
  secret_string = jsonencode(merge(local.messaging_placeholders, {
    NODE_ENV                    = "production"
    APP_ENV                     = var.environment
    PORT                        = "3000"
    LOG_LEVEL                   = "info"
    DATABASE_URL                = local.database_url.notification
    AWS_REGION                  = var.aws_region
    EMAIL_PROVIDER              = "ses"
    OTEL_SERVICE_NAME           = "notification-service"
    OTEL_EXPORTER_OTLP_ENDPOINT = "http://alloy.observability.svc:4318"
  }))
}
