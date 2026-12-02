provider "hcs" {
  region       = var.region
  project_name = var.project_name
  cloud        = var.cloud
  access_key   = var.access_key
  secret_key   = var.secret_key
  cacert_file  = var.cacert_file
  insecure     = var.insecure
}

variable "region" {
  type    = string
  default = null
}

variable "project_name" {
  type    = string
  default = null
}

variable "cloud" {
  type    = string
  default = null
}

variable "access_key" {
  type      = string
  sensitive = true
  default   = null
}

variable "secret_key" {
  type      = string
  sensitive = true
  default   = null
}

variable "cacert_file" {
  type    = string
  default = null
}

variable "insecure" {
  description = "是否跳过服务端 TLS 证书校验"
  type        = bool
  default     = true
}
