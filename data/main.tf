data "aws_caller_identity" "current" {}

locals {
  name       = "fiapx-${var.environment}"
  account_id = data.aws_caller_identity.current.account_id
  tags = {
    Project   = "fiapx"
    Env       = var.environment
    ManagedBy = "terraform"
    Root      = "data"
  }
}

module "vpc" {
  source = "./modules/vpc"

  name                 = local.name
  vpc_cidr             = var.vpc_cidr
  availability_zones   = var.availability_zones
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  single_nat_gateway   = var.single_nat_gateway
  tags                 = local.tags
}
