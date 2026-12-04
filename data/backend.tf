# Após scripts/bootstrap-state.sh:
#   cp backend.hcl.example backend.hcl  # edite o bucket
#   terraform init -backend-config=backend.hcl

terraform {
  backend "s3" {
    # bucket         = "fiapx-tfstate-<account-id>"
    # key            = "data/homolog/terraform.tfstate"
    # region         = "us-east-1"
    # dynamodb_table = "fiapx-tflock"
    # encrypt        = true
  }
}
