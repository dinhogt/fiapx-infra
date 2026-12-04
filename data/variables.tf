variable "aws_region" {
  type        = string
  description = "Região AWS (B8)"
  default     = "us-east-1"
}

variable "environment" {
  type        = string
  description = "Ambiente (só homolog na cloud, D20)"
  default     = "homolog"

  validation {
    condition     = var.environment == "homolog"
    error_message = "Root data/ na AWS só provisiona homolog (D20)."
  }
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "availability_zones" {
  type    = list(string)
  default = ["us-east-1a", "us-east-1b"]
}

variable "public_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.10.0/24", "10.0.20.0/24"]
}

variable "single_nat_gateway" {
  type        = bool
  description = "1 NAT (finops D22)"
  default     = true
}

variable "db_name" {
  type    = string
  default = "fiapx"
}

variable "db_master_username" {
  type    = string
  default = "fiapx_master"
}

variable "db_instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "db_allocated_storage" {
  type    = number
  default = 20
}

variable "db_engine_version" {
  type    = string
  default = "16"
}

variable "redis_node_type" {
  type    = string
  default = "cache.t4g.micro"
}

variable "budget_limit_usd" {
  type        = number
  description = "Teto AWS Budgets (D22)"
  default     = 50
}

variable "budget_alert_email" {
  type        = string
  description = "E-mail para alertas do Budget (opcional; confirme a inscrição SNS)"
  default     = ""
}

variable "jwt_kid" {
  type        = string
  description = "kid da chave RS256 (auth)"
  default     = "homolog-1"
}
