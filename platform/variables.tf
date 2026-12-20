variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "environment" {
  type    = string
  default = "homolog"

  validation {
    condition     = var.environment == "homolog"
    error_message = "Root platform/ na AWS só provisiona homolog (D20)."
  }
}

variable "tf_state_bucket" {
  type        = string
  description = "Bucket do state (vazio = fiapx-tfstate-<accountId>)"
  default     = ""
}

variable "cluster_version" {
  type        = string
  description = "Versão EKS (ADR-009)"
  default     = "1.35"
}

variable "enable_helm_releases" {
  type        = bool
  description = "Instala add-ons Helm (CA, KEDA, observability). Desligar só para smoke de plan parcial."
  default     = true
}

variable "jwt_audience" {
  type    = string
  default = "fiapx-api"
}

variable "ses_from_email" {
  type        = string
  description = "Remetente SES verificado (F7.6): EMAIL_FROM do notification e escopo da IRSA SES."
  default     = ""

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+$", var.ses_from_email))
    error_message = "ses_from_email e obrigatorio (EMAIL_FROM do notification-service)."
  }
}

variable "apps_desired_size" {
  type    = number
  default = 2
}

variable "apps_min_size" {
  type    = number
  default = 2
}

variable "apps_max_size" {
  type    = number
  default = 3
}

variable "worker_desired_size" {
  type    = number
  default = 1
}

variable "worker_min_size" {
  type    = number
  default = 1
}

variable "worker_max_size" {
  type    = number
  default = 3
}

variable "enable_jwt_authorizer" {
  type        = bool
  description = "Cria o authorizer JWT e as rotas protegidas (T06). Exige o auth-service servindo /.well-known/openid-configuration."
  default     = false
}

variable "cluster_admin_role_names" {
  type        = list(string)
  description = "Roles IAM (nome) com acesso admin ao EKS via access entry: CI (gha-fiapx-infra) e operador humano da conta (OrganizationAccountAccessRole)."
  default     = ["gha-fiapx-infra", "OrganizationAccountAccessRole"]
}

variable "deploy_role_names" {
  type        = list(string)
  description = "Roles de CI dos servicos (B15): admin apenas no namespace fiapx para o deploy."
  default = [
    "gha-fiapx-auth-service",
    "gha-fiapx-video-service",
    "gha-fiapx-video-worker",
    "gha-fiapx-notification-service",
  ]
}
