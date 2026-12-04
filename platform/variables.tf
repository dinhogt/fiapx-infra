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
  default     = "1.31"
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
  description = "Remetente SES verificado (F7.6). Vazio = IRSA SES com Resource *."
  default     = ""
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
