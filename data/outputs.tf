output "account_id" {
  value = local.account_id
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "vpc_cidr" {
  value = module.vpc.vpc_cidr
}

output "public_subnet_ids" {
  value = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.vpc.private_subnet_ids
}

output "rds_endpoint" {
  value = aws_db_instance.this.address
}

output "rds_port" {
  value = aws_db_instance.this.port
}

output "rds_security_group_id" {
  value = aws_security_group.rds.id
}

output "rds_master_user_secret_arn" {
  description = "Secret nativo do master (manage_master_user_password)"
  value       = try(aws_db_instance.this.master_user_secret[0].secret_arn, null)
  sensitive   = true
}

output "redis_primary_endpoint" {
  value = aws_elasticache_replication_group.this.primary_endpoint_address
}

output "redis_security_group_id" {
  value = aws_security_group.redis.id
}

output "videos_bucket_name" {
  value = aws_s3_bucket.videos.bucket
}

output "videos_bucket_arn" {
  value = aws_s3_bucket.videos.arn
}

output "secret_arns" {
  description = "ARNs Secrets Manager (CD / db-init)"
  value = {
    redis        = aws_secretsmanager_secret.redis.arn
    jwt          = aws_secretsmanager_secret.jwt.arn
    db_init      = aws_secretsmanager_secret.db_init.arn
    auth         = aws_secretsmanager_secret.auth.arn
    video        = aws_secretsmanager_secret.video.arn
    worker       = aws_secretsmanager_secret.worker.arn
    notification = aws_secretsmanager_secret.notification.arn
  }
}

output "budget_sns_topic_arn" {
  value = aws_sns_topic.budget.arn
}
