locals {
  environment = "dev"
  name        = "wordpress"
}

provider "aws" {
  region = var.region

  default_tags {
    tags = { Project = "wordpress", Environment = local.environment, ManagedBy = "terraform" }
  }
}

module "network" {
  source = "../../modules/network"
  name   = local.name
}

module "database" {
  source            = "../../modules/database"
  name              = local.name
  subnet_ids        = module.network.private_subnet_ids
  security_group_id = module.network.db_sg_id
}

module "web" {
  source            = "../../modules/web"
  name              = local.name
  environment       = local.environment
  region            = var.region
  subnet_id         = module.network.public_subnet_id
  security_group_id = module.network.web_sg_id
  db_host           = module.database.address
  db_secret_arn     = module.database.secret_arn
  domain_name       = "mahads.mifrahzia.com"
  cert_email        = "mbaig@cinnova.com"
}
