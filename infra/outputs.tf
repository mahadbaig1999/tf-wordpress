output "site_url" {
  value = "http://${aws_eip.web.public_ip}"
}
