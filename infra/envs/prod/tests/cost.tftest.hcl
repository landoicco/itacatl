# Prices prod's worst month against the $30 ceiling, offline, with no account at any pricing
# service. What it can price is the fixed part of the bill: the values prod sets in main.tf's
# locals, which the modules' own tests show they apply. What it cannot price (traffic, logs, a
# resource type nobody priced) is bounded elsewhere: the usage allowance below, the free tiers and
# infra/resource-types.txt (docs/infra-plan.md#estimated-monthly-cost-if-left-running).

mock_provider "aws" {
  source = "../../testing/aws"
}

override_data {
  target = module.network.data.aws_availability_zones.available
  values = {
    names = ["us-east-1a", "us-east-1b", "us-east-1c"]
  }
}

variables {
  alarm_email = "alerts@example.com"

  ceiling_usd = 30

  # On-demand prices in us-east-1, in USD, from the JSON files behind AWS's pricing pages, taken on
  # 2026-12-29. Refresh them, and the estimate's table, when AWS changes a price.
  prices = {
    hours_per_month = 730
    rds_instance_hour = {
      "db.t4g.micro" = 0.016
    }
    rds_gp3_gb_month = 0.115
    ebs_gp3_gb_month = 0.08
    public_ipv4_hour = 0.005
    secret_month     = 0.40
  }

  # S3, CloudFront, ECR and CloudWatch, which bill by use; most of it falls in the always-free
  # tiers at a small marketplace's traffic.
  usage_allowance_usd = 2
}

run "the_worst_month_fits_the_ceiling" {
  command = plan

  assert {
    condition = (
      # Compute at the spot cap, every hour of the month, plus its root volume
      local.backend_spot_max_price * var.prices.hours_per_month +
      local.backend_root_volume_gb * var.prices.ebs_gp3_gb_month +
      # The Elastic IP, CloudFront's origin
      var.prices.public_ipv4_hour * var.prices.hours_per_month +
      # The database; a class with no price here counts as over the ceiling
      lookup(var.prices.rds_instance_hour, local.database_instance_class, var.ceiling_usd) * var.prices.hours_per_month +
      local.database_storage_gb * var.prices.rds_gp3_gb_month +
      # The database's master password
      var.prices.secret_month +
      var.usage_allowance_usd
    ) <= var.ceiling_usd
    error_message = "Prod's worst month would pass the $30 ceiling, or uses a database class with no price in this file. Redesign, or price the new class from AWS's pricing pages."
  }
}
