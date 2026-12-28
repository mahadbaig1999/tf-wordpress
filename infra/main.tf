provider "aws" {
  region = var.region

  default_tags {
    tags = { Project = "wordpress", Environment = "dev", ManagedBy = "terraform" }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

# Network: no NAT gateway, to save credits
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.9"

  name = "wordpress"
  cidr = "10.0.0.0/16"

  azs             = slice(data.aws_availability_zones.available.names, 0, 2)
  public_subnets  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnets = ["10.0.11.0/24", "10.0.12.0/24"]
}

# Firewall for the web server
resource "aws_security_group" "web" {
  name   = "wordpress-web"
  vpc_id = module.vpc.vpc_id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Package downloads and AWS APIs"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Firewall for the database
resource "aws_security_group" "db" {
  name   = "wordpress-db"
  vpc_id = module.vpc.vpc_id

  ingress {
    description     = "MySQL from the web server only"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }
}

module "db" {
  source  = "terraform-aws-modules/rds/aws"
  version = "~> 7.2"

  identifier     = "wordpress"
  engine         = "mysql"
  engine_version = "8.4"
  instance_class = "db.t4g.micro"

  allocated_storage = 20
  storage_encrypted = true

  db_name  = "wordpress"
  username = "dbadmin"
  port     = 3306

  manage_master_user_password = true # password lives in Secrets Manager

  create_db_subnet_group    = true
  subnet_ids                = module.vpc.private_subnets
  vpc_security_group_ids    = [aws_security_group.db.id]
  publicly_accessible       = false
  create_db_parameter_group = false
  create_db_option_group    = false

  backup_retention_period = 1

  # Demo settings only: allow a clean destroy
  skip_final_snapshot = true
  deletion_protection = false
}

module "ec2" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "~> 6.4"

  name          = "wordpress"
  instance_type = "t3.micro"

  subnet_id                   = module.vpc.public_subnets[0]
  associate_public_ip_address = true
  create_security_group       = false
  vpc_security_group_ids      = [aws_security_group.web.id]
  iam_instance_profile        = aws_iam_instance_profile.wp.name
  ignore_ami_changes          = true # a newer OS image won't replace the server

  root_block_device = {
    encrypted = true
    size      = 10
    type      = "gp3"
  }

  # Startup script, with these values filled in
  user_data = templatefile("${path.module}/user_data.sh", {
    region     = var.region
    db_host    = module.db.db_instance_address
    secret_arn = module.db.db_instance_master_user_secret_arn
    param_name = local.db_password_parameter
  })
  user_data_replace_on_change = true

  depends_on = [
    module.vpc,
    aws_iam_role_policy.wp,
    aws_iam_role_policy_attachment.ssm,
  ]
}

resource "aws_eip" "web" {
  instance = module.ec2.id
  domain   = "vpc"
}
