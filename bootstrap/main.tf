data "aws_caller_identity" "current" {}

data "tls_certificate" "github" {
  url = "https://token.actions.githubusercontent.com"
}

resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.github.certificates[0].sha1_fingerprint]

  tags = {
    Name = "github-actions"
  }
}

data "aws_iam_policy_document" "gha_trust" {
  for_each = var.github_repos

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      # Repos com "immutable subject" emitem repo:<owner>@<id>/<repo>@<id>:...
      values = [
        "repo:${var.github_org}/${each.key}:${each.value.sub_suffix}",
        "repo:${var.github_org}@*/${each.key}@*:${each.value.sub_suffix}",
      ]
    }
  }
}

resource "aws_iam_role" "gha" {
  for_each = var.github_repos

  name                 = "gha-fiapx-${each.value.role_suffix}"
  description          = "GitHub OIDC CD for ${var.github_org}/${each.key} (ADR-013)"
  assume_role_policy   = data.aws_iam_policy_document.gha_trust[each.key].json
  max_session_duration = 3600

  tags = {
    Name = "gha-fiapx-${each.value.role_suffix}"
    Repo = "${var.github_org}/${each.key}"
  }
}

# Lab FIAP: PowerUserAccess (igual ao atalho do modelo). Infra também precisa criar roles IRSA.
resource "aws_iam_role_policy_attachment" "power_user" {
  for_each = var.attach_power_user ? var.github_repos : {}

  role       = aws_iam_role.gha[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

# IAM limitado para o repo de infra (criar IRSA / policies no apply de platform).
data "aws_iam_policy_document" "infra_iam" {
  statement {
    sid = "IamForTerraformIrsa"
    actions = [
      "iam:CreateRole",
      "iam:DeleteRole",
      "iam:GetRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:PassRole",
      "iam:TagRole",
      "iam:UntagRole",
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy",
      "iam:PutRolePolicy",
      "iam:DeleteRolePolicy",
      "iam:GetRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:CreateOpenIDConnectProvider",
      "iam:DeleteOpenIDConnectProvider",
      "iam:GetOpenIDConnectProvider",
      "iam:TagOpenIDConnectProvider",
      "iam:CreatePolicy",
      "iam:DeletePolicy",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListPolicyVersions",
      "iam:CreatePolicyVersion",
      "iam:DeletePolicyVersion",
      "iam:TagPolicy",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "infra_iam" {
  name   = "fiapx-infra-iam-irsa"
  role   = aws_iam_role.gha["fiapx-infra"].id
  policy = data.aws_iam_policy_document.infra_iam.json
}
