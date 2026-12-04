variable "name" { type = string }
variable "cluster_version" { type = string }
variable "vpc_id" { type = string }
variable "subnet_ids" { type = list(string) }

variable "apps_desired_size" { type = number }
variable "apps_min_size" { type = number }
variable "apps_max_size" { type = number }

variable "worker_desired_size" { type = number }
variable "worker_min_size" { type = number }
variable "worker_max_size" { type = number }

variable "tags" {
  type    = map(string)
  default = {}
}

variable "kms_alias_name" {
  type        = string
  description = "Alias KMS sem prefixo alias/ (ex.: fiapx-homolog-eks)"
  default     = ""
}
