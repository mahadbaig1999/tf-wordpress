variable "name" { type = string }
variable "environment" { type = string }
variable "region" { type = string }
variable "subnet_id" { type = string }
variable "security_group_id" { type = string }
variable "db_host" { type = string }
variable "db_secret_arn" { type = string }
variable "domain_name" {
  type    = string
  default = "" # empty skips the certificate
}
variable "cert_email" {
  type    = string
  default = ""
}
