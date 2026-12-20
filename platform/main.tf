data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  name         = "fiapx-${var.environment}"
  account_id   = data.aws_caller_identity.current.account_id
  state_bucket = var.tf_state_bucket != "" ? var.tf_state_bucket : "fiapx-tfstate-${local.account_id}"
  tags = {
    Project   = "fiapx"
    Env       = var.environment
    ManagedBy = "terraform"
    Root      = "platform"
  }
}

data "terraform_remote_state" "data" {
  backend = "s3"
  config = {
    bucket = local.state_bucket
    key    = "data/${var.environment}/terraform.tfstate"
    region = var.aws_region
  }
}

locals {
  vpc_id             = data.terraform_remote_state.data.outputs.vpc_id
  vpc_cidr           = data.terraform_remote_state.data.outputs.vpc_cidr
  private_subnet_ids = data.terraform_remote_state.data.outputs.private_subnet_ids
  public_subnet_ids  = data.terraform_remote_state.data.outputs.public_subnet_ids
  rds_sg_id          = data.terraform_remote_state.data.outputs.rds_security_group_id
  redis_sg_id        = data.terraform_remote_state.data.outputs.redis_security_group_id
  videos_bucket_name = data.terraform_remote_state.data.outputs.videos_bucket_name
  videos_bucket_arn  = data.terraform_remote_state.data.outputs.videos_bucket_arn
  secret_arns        = data.terraform_remote_state.data.outputs.secret_arns
}

module "eks" {
  source = "./modules/eks"

  name                = local.name
  cluster_version     = var.cluster_version
  vpc_id              = local.vpc_id
  subnet_ids          = local.private_subnet_ids
  apps_desired_size   = var.apps_desired_size
  apps_min_size       = var.apps_min_size
  apps_max_size       = var.apps_max_size
  worker_desired_size = var.worker_desired_size
  worker_min_size     = var.worker_min_size
  worker_max_size     = var.worker_max_size
  kms_alias_name      = "fiapx-${var.environment}-eks"
  admin_role_arns     = [for r in var.cluster_admin_role_names : "arn:aws:iam::${local.account_id}:role/${r}"]
  deployer_role_arns  = [for r in var.deploy_role_names : "arn:aws:iam::${local.account_id}:role/${r}"]
  tags                = local.tags
}

# RDS / Redis: SG→SG a partir dos nodes (além do CIDR liberado no data/)
resource "aws_security_group_rule" "rds_from_nodes" {
  type                     = "ingress"
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  security_group_id        = local.rds_sg_id
  source_security_group_id = module.eks.node_security_group_id
  description              = "Postgres from EKS nodes"
}

resource "aws_security_group_rule" "redis_from_nodes" {
  type                     = "ingress"
  from_port                = 6379
  to_port                  = 6379
  protocol                 = "tcp"
  security_group_id        = local.redis_sg_id
  source_security_group_id = module.eks.node_security_group_id
  description              = "Valkey from EKS nodes"
}

# S-05 — NodePorts auth/video só da VPC
resource "aws_security_group_rule" "nodeports_from_vpc" {
  type              = "ingress"
  from_port         = 30081
  to_port           = 30082
  protocol          = "tcp"
  security_group_id = module.eks.node_security_group_id
  cidr_blocks       = [local.vpc_cidr]
  description       = "NodePorts auth/video from VPC (S-05)"
}
