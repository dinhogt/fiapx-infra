output "aws_account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "github_oidc_provider_arn" {
  value = aws_iam_openid_connect_provider.github.arn
}

output "gha_role_arns" {
  description = "ARNs para secrets AWS_ROLE_ARN em cada repo GitHub"
  value = {
    for k, role in aws_iam_role.gha : k => role.arn
  }
}

output "tfstate_bucket_hint" {
  value = "fiapx-tfstate-${data.aws_caller_identity.current.account_id}"
}

output "next_steps" {
  value = <<-EOT
    1) Em cada repo GitHub, secret AWS_ROLE_ARN = ARN correspondente (outputs.gha_role_arns).
    2) Reaplicar bucket policy do state:
         STATE_ADMIN_ROLE_ARNS=<arn gha-fiapx-infra> ./scripts/bootstrap-state.sh
    3) F7.2: root data/ com backend key data/homolog/terraform.tfstate
  EOT
}
