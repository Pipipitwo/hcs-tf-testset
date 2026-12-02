provider "hcs" {
  region       = var.region
  project_name = var.project_name
  cloud        = var.cloud
  access_key   = var.access_key
  secret_key   = var.secret_key
  insecure     = var.insecure
}
