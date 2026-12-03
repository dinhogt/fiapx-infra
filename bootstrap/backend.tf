# Backend remoto (após scripts/bootstrap-state.sh).
# terraform init -backend-config=backend.hcl

terraform {
  backend "s3" {
    # bucket         = "fiapx-tfstate-<account-id>"
    # key            = "bootstrap/terraform.tfstate"
    # region         = "us-east-1"
    # dynamodb_table = "fiapx-tflock"
    # encrypt        = true
  }
}
