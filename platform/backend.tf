# Após bootstrap-state + apply de data/:
#   cp backend.hcl.example backend.hcl
#   terraform init -backend-config=backend.hcl

terraform {
  backend "s3" {
    # bucket         = "fiapx-tfstate-<account-id>"
    # key            = "platform/homolog/terraform.tfstate"
    # region         = "us-east-1"
    # dynamodb_table = "fiapx-tflock"
    # encrypt        = true
  }
}
