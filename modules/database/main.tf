module "db" {
  source  = "terraform-aws-modules/rds/aws"
  version = "~> 7.2"

  identifier     = var.name
  engine         = "mysql"
  engine_version = "8.4"
  instance_class = "db.t4g.micro"

  allocated_storage = 20
  storage_encrypted = true

  db_name  = "wordpress"
  username = "dbadmin"
  port     = 3306

  manage_master_user_password = true

  create_db_subnet_group    = true
  subnet_ids                = var.subnet_ids
  vpc_security_group_ids    = [var.security_group_id]
  publicly_accessible       = false
  create_db_parameter_group = false
  create_db_option_group    = false

  backup_retention_period = 1

  # Demo settings only: allow a clean destroy
  skip_final_snapshot = true
  deletion_protection = false
}
