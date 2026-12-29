output "public_subnet_id" {
  value      = module.vpc.public_subnets[0]
  depends_on = [module.vpc] # internet route must exist before the server boots
}

output "private_subnet_ids" {
  value = module.vpc.private_subnets
}

output "web_sg_id" {
  value = aws_security_group.web.id
}

output "db_sg_id" {
  value = aws_security_group.db.id
}
