variable "aws_region" {
  type        = string
  description = "Região AWS (B8: us-east-1)"
  default     = "us-east-1"
}

variable "github_org" {
  type        = string
  description = "Organização/usuário GitHub dono dos repos (D10)"
  default     = "dinhogt"
}

variable "github_repos" {
  type = map(object({
    # Nome curto da role IAM (prefixo gha- aplicado no resource)
    role_suffix = string
    # Escopo do trust: ref de branch ou environment (ex.: repo:ORG/NAME:ref:refs/heads/develop)
    # StringLike pattern relativo a `repo:ORG/NAME:` — use `*` para qualquer ref (lab).
    sub_suffix = string
  }))
  description = "Repos FIAP X e sufixo do claim sub OIDC"
  default = {
    "fiapx-infra" = {
      role_suffix = "infra"
      sub_suffix  = "*"
    }
    "fiapx-auth-service" = {
      role_suffix = "auth-service"
      sub_suffix  = "*"
    }
    "fiapx-video-service" = {
      role_suffix = "video-service"
      sub_suffix  = "*"
    }
    "fiapx-video-worker" = {
      role_suffix = "video-worker"
      sub_suffix  = "*"
    }
    "fiapx-notification-service" = {
      role_suffix = "notification-service"
      sub_suffix  = "*"
    }
  }
}

variable "attach_power_user" {
  type        = bool
  description = "Anexa PowerUserAccess (atalho de lab FIAP). Desligar e usar policies custom em produção."
  default     = true
}
