locals {
  location     = lookup(var.regions, var.loc, "uksouth")
  rg_name      = "rg-${var.short}-${var.loc}-${terraform.workspace}-002"
  sub_budget   = "conbudg-${var.short}-${var.loc}-${terraform.workspace}-002"
  rg_budget    = "conbudg-${var.short}-${var.loc}-${terraform.workspace}-003"
  anomaly_name = "cmalert-${var.short}-${var.loc}-${terraform.workspace}-002"
  start_date   = formatdate("YYYY-MM-01'T'00:00:00Z", timestamp())
}

data "azurerm_subscription" "current" {}

module "tags" {
  source  = "libre-devops/tags/azurerm"
  version = "~> 4.0"

  environment     = "prd"
  cost_centre     = "1888/67"
  owner           = "platform@example.com"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
  additional_tags = { Application = "terraform-azurerm-cost-management" }
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 4.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

# Complete call: a subscription budget (two notifications, actual and forecasted, plus a tag filter),
# a resource-group budget, and a cost anomaly alert. All are free metadata resources.
module "cost_management" {
  source = "../../"

  subscription_budgets = {
    (local.sub_budget) = {
      subscription_id = data.azurerm_subscription.current.id
      amount          = 1000
      time_grain      = "Monthly"
      time_period     = { start_date = local.start_date }

      notifications = {
        "actual-80" = {
          operator       = "GreaterThanOrEqualTo"
          threshold      = 80
          threshold_type = "Actual"
          contact_emails = ["platform@example.com"]
        }
        "forecast-100" = {
          operator       = "GreaterThan"
          threshold      = 100
          threshold_type = "Forecasted"
          contact_roles  = ["Owner"]
        }
      }

      # Scope the budget to production-tagged spend only.
      filter = {
        tags = [{ name = "Environment", values = ["prd"] }]
      }
    }
  }

  resource_group_budgets = {
    (local.rg_budget) = {
      resource_group_id = module.rg.ids[local.rg_name]
      amount            = 200
      time_period       = { start_date = local.start_date }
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

  cost_anomaly_alerts = {
    (local.anomaly_name) = {
      subscription_id = data.azurerm_subscription.current.id
      display_name    = "Subscription cost anomaly"
      email_subject   = "A cost anomaly was detected"
      email_addresses = ["platform@example.com"]
      message         = "Investigate the anomalous spend in the Azure portal."
    }
  }
}
