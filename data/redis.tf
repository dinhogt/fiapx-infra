# ADR-008 / D24 — ElastiCache Valkey Multi-AZ, TLS + AUTH + SSE + snapshot diário.

resource "random_password" "redis_auth" {
  length  = 32
  special = false
}

resource "aws_security_group" "redis" {
  name        = "${local.name}-redis"
  description = "ElastiCache Valkey — ingress via VPC / nodes (platform/)"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description = "Valkey TLS from VPC"
    from_port   = 6379
    to_port     = 6379
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    description = "All egress"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${local.name}-redis-sg" })
}

resource "aws_elasticache_subnet_group" "this" {
  name       = "${local.name}-redis"
  subnet_ids = module.vpc.private_subnet_ids
  tags       = local.tags
}

resource "aws_elasticache_replication_group" "this" {
  replication_group_id = "${local.name}-valkey"
  description          = "FIAP X Valkey Multi-AZ (ADR-008)"

  engine               = "valkey"
  engine_version       = "7.2"
  node_type            = var.redis_node_type
  port                 = 6379
  parameter_group_name = "default.valkey7"

  num_cache_clusters         = 2
  automatic_failover_enabled = true
  multi_az_enabled           = true

  transit_encryption_enabled = true
  at_rest_encryption_enabled = true
  auth_token                 = random_password.redis_auth.result

  subnet_group_name  = aws_elasticache_subnet_group.this.name
  security_group_ids = [aws_security_group.redis.id]

  snapshot_retention_limit = 1
  snapshot_window          = "05:00-06:00"
  maintenance_window       = "sun:06:00-sun:07:00"

  apply_immediately          = true
  auto_minor_version_upgrade = true

  tags = merge(local.tags, { Name = "${local.name}-valkey" })
}
