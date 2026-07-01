locals {
  location    = lookup(var.regions, var.loc, "uksouth")
  rg_name     = "rg-${var.short}-${var.loc}-${terraform.workspace}-001"
  budget_name = "conbudg-${var.short}-${var.loc}-${terraform.workspace}-001"
}

module "tags" {
  source  = "libre-devops/tags/azurerm"
  version = "~> 4.0"

  cost_centre     = "1888/67"
  owner           = "platform@example.com"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 4.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

# Minimal call: one resource-group budget with a single actual-spend notification. The budget is free
# metadata; start_date is the first of the current month (time_period is ignored after create).
module "cost_management" {
  source = "../../"

  resource_group_budgets = {
    (local.budget_name) = {
      resource_group_id = module.rg.ids[local.rg_name]
      amount            = 100
      time_period       = { start_date = formatdate("YYYY-MM-01'T'00:00:00Z", timestamp()) }
      notifications = {
        "actual-90" = {
          operator       = "GreaterThanOrEqualTo"
          threshold      = 90
          threshold_type = "Actual"
          contact_emails = ["platform@example.com"]
        }
      }
    }
  }
}
