# The production environment: every module wired together. Each module joins here in the PR that
# adds it, so this stack can always be planned as a whole.

locals {
  name = "${var.project}-prod"

  # What drives the fixed part of the bill, set here rather than left to the modules' defaults so
  # tests/cost.tftest.hcl can price it against the $30 ceiling (docs/infra-plan.md#cost-rules).
  database_instance_class = "db.t4g.micro"
  database_storage_gb     = 20
  backend_root_volume_gb  = 8
  backend_spot_max_price  = 0.0125
}

module "network" {
  source = "../../modules/network"
  name   = local.name
}

module "database" {
  source     = "../../modules/database"
  name       = local.name
  vpc_id     = module.network.vpc_id
  subnet_ids = module.network.private_subnet_ids

  instance_class      = local.database_instance_class
  allocated_storage   = local.database_storage_gb
  deletion_protection = var.database_deletion_protection
}

module "backend" {
  source     = "../../modules/backend"
  name       = local.name
  vpc_id     = module.network.vpc_id
  subnet_ids = module.network.public_subnet_ids

  root_volume_size = local.backend_root_volume_gb
  spot_max_price   = local.backend_spot_max_price
  seed_file        = var.seed_file

  database_security_group_id      = module.database.security_group_id
  database_address                = module.database.address
  database_name                   = module.database.database_name
  database_resource_id            = module.database.resource_id
  database_master_user_secret_arn = module.database.master_user_secret_arn
}

module "frontend" {
  source                     = "../../modules/frontend"
  name                       = local.name
  backend_origin_domain_name = module.backend.origin_domain_name
  backend_origin_port        = module.backend.origin_port
  backend_origin_secret      = module.backend.origin_secret
  domain                     = var.domain
}

module "observability" {
  source                    = "../../modules/observability"
  name                      = local.name
  alarm_email               = var.alarm_email
  autoscaling_group_name    = module.backend.autoscaling_group_name
  backend_metrics_namespace = module.backend.metrics_namespace
  database_identifier       = module.database.identifier
  distribution_id           = module.frontend.distribution_id
}
