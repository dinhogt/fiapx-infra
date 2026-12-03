provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "fiapx"
      Env       = "shared"
      ManagedBy = "terraform"
      Root      = "bootstrap"
    }
  }
}
