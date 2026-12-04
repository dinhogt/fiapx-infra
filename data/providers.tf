provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "fiapx"
      Env       = var.environment
      ManagedBy = "terraform"
      Root      = "data"
    }
  }
}
