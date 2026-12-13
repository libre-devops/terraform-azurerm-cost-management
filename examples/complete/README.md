<!--
  Header for the complete example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete example

Exercises the fuller surface of this module. The environment comes from the Terraform workspace
(`terraform.workspace`), not a variable. Run it with `just e2e complete`, which applies the stack
then always destroys it.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
# Complete call: the full cost management surface. Budgets (subscription and resource group, with a
# management group budget gated behind var.management_group_id), a cost anomaly alert, recurring cost
# exports (subscription and resource group scope, into a private storage container; billing account
# scope gated behind var.billing_account_id), saved cost views at both scopes, and a scheduled action
# emailing the subscription view monthly. Export recurrence must start in the future, so those dates
# are derived from the apply timestamp. Blocks are ordered by dependency, top to bottom.
locals {
  location     = lookup(var.regions, var.loc, "uksouth")
  rg_name      = "rg-${var.short}-${var.loc}-${terraform.workspace}-002"
  sub_budget   = "conbudg-${var.short}-${var.loc}-${terraform.workspace}-002"
  rg_budget    = "conbudg-${var.short}-${var.loc}-${terraform.workspace}-003"
  mg_budget    = "conbudg-${var.short}-mg-${terraform.workspace}-001"
  anomaly_name = "cmalert-${var.short}-${var.loc}-${terraform.workspace}-002"
  start_date   = formatdate("YYYY-MM-01'T'00:00:00Z", timestamp())

  # Cost export, view, and scheduled action names are letters and numbers only (Azure rejects
  # dashes there), so they use the convention's no-dash form.
  export_sub_name = "cmexport${var.short}${var.loc}${terraform.workspace}001"
  export_rg_name  = "cmexport${var.short}${var.loc}${terraform.workspace}002"
  export_ba_name  = "cmexport${var.short}${var.loc}${terraform.workspace}003"
  view_sub_name   = "cmview${var.short}${var.loc}${terraform.workspace}001"
  view_rg_name    = "cmview${var.short}${var.loc}${terraform.workspace}002"
  sa_name         = "cmsa${var.short}${var.loc}${terraform.workspace}001"

  # Exports must start in the future when created; give the start a two day margin and run for a year.
  export_container = "cost-exports"
  export_sa_name   = "st${var.short}${var.loc}cm${substr(sha1(data.azurerm_subscription.current.subscription_id), 0, 8)}"
  export_start     = formatdate("YYYY-MM-DD'T'00:00:00Z", timeadd(timestamp(), "48h"))
  export_end       = formatdate("YYYY-MM-DD'T'00:00:00Z", timeadd(timestamp(), "8760h"))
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
  version = "~> 5.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

# Destination storage for the cost exports, composed from the storage module. DISPOSABLE EXAMPLE
# EXCEPTION (probed live): the azurerm export resources ride an Exports API older than 2023-08-01,
# and that API cannot deliver to a firewalled account no matter what (the newer firewall-capable flow
# gives the export a system-assigned identity with a scoped Storage Blob Data Contributor grant, and
# is not yet surfaced by the provider). So this example account allows public network reach; data
# access still requires Entra ID or a key. A real deployment keeps the account firewalled and creates
# the export through the portal or the 2023-08-01+ API until the provider catches up. The account
# name suffix is hashed from the subscription id: globally unique enough while staying known at plan.
module "export_storage" {
  source  = "libre-devops/storage-account/azurerm"
  version = "~> 5.0"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  storage_accounts = {
    (local.export_sa_name) = {
      network_rules = {
        default_action = "Allow"
      }
    }
  }
}

resource "azurerm_storage_container" "exports" {
  name                  = local.export_container
  storage_account_id    = module.export_storage.ids[local.export_sa_name]
  container_access_type = "private"
}

# Complete call: budgets at every scope, an anomaly alert, exports, views, and a scheduled email of
# the subscription view. The management group budget and billing account export are gated behind
# their variables (null by default) because the CI principal holds neither management-group nor
# billing-account permissions; the mocked tests cover both shapes.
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

  management_group_budgets = var.management_group_id == null ? {} : {
    (local.mg_budget) = {
      management_group_id = var.management_group_id
      amount              = 5000
      time_period         = { start_date = local.start_date }
      notifications = {
        "actual-90" = {
          operator       = "GreaterThanOrEqualTo"
          threshold      = 90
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

  subscription_exports = {
    (local.export_sub_name) = {
      subscription_id              = data.azurerm_subscription.current.id
      storage_container_id         = azurerm_storage_container.exports.id
      recurrence_period_start_date = local.export_start
      recurrence_period_end_date   = local.export_end
      export_type                  = "ActualCost"
    }
  }

  resource_group_exports = {
    (local.export_rg_name) = {
      resource_group_id            = module.rg.ids[local.rg_name]
      storage_container_id         = azurerm_storage_container.exports.id
      root_folder_path             = "rg-exports"
      recurrence_type              = "Weekly"
      recurrence_period_start_date = local.export_start
      recurrence_period_end_date   = local.export_end
      time_frame                   = "WeekToDate"
    }
  }

  billing_account_exports = var.billing_account_id == null ? {} : {
    (local.export_ba_name) = {
      billing_account_id           = var.billing_account_id
      storage_container_id         = azurerm_storage_container.exports.id
      recurrence_period_start_date = local.export_start
      recurrence_period_end_date   = local.export_end
    }
  }

  subscription_views = {
    (local.view_sub_name) = {
      subscription_id = data.azurerm_subscription.current.id
      display_name    = "Monthly cost by service"
      chart_type      = "StackedColumn"
      timeframe       = "MonthToDate"
      dataset = {
        granularity = "Monthly"
        groupings   = [{ type = "Dimension", name = "ServiceName" }]
        sortings    = [{ direction = "Descending", name = "Cost" }]
      }
      kpis = [{ type = "Budget" }, { type = "Forecast" }]
      # Azure requires exactly three pivots on a non-Table view (the module defaults them when
      # omitted, as the resource group view below demonstrates).
      pivots = [
        { type = "Dimension", name = "ServiceName" },
        { type = "Dimension", name = "ResourceGroupName" },
        { type = "Dimension", name = "ResourceLocation" },
      ]
    }
  }

  resource_group_views = {
    (local.view_rg_name) = {
      resource_group_id = module.rg.ids[local.rg_name]
      display_name      = "Resource group daily cost"
      chart_type        = "Line"
      dataset = {
        granularity = "Daily"
      }
    }
  }

  cost_management_scheduled_actions = {
    (local.sa_name) = {
      subscription_view_key = local.view_sub_name
      display_name          = "Monthly cost report"
      email_address_sender  = "platform@example.com"
      email_addresses       = ["platform@example.com"]
      email_subject         = "Monthly Azure cost report"
      message               = "Automated monthly cost view for the subscription."
      frequency             = "Monthly"
      day_of_month          = 1
      hour_of_day           = 9
      start_date            = local.export_start
      end_date              = local.export_end
    }
  }
}
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.0.0, < 6.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 5.0.0, < 6.0.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_cost_management"></a> [cost\_management](#module\_cost\_management) | ../../ | n/a |
| <a name="module_export_storage"></a> [export\_storage](#module\_export\_storage) | libre-devops/storage-account/azurerm | ~> 5.0 |
| <a name="module_rg"></a> [rg](#module\_rg) | libre-devops/rg/azurerm | ~> 5.0 |
| <a name="module_tags"></a> [tags](#module\_tags) | libre-devops/tags/azurerm | ~> 4.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [azurerm_storage_container.exports](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_container) | resource |
| [azurerm_subscription.current](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/subscription) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_billing_account_id"></a> [billing\_account\_id](#input\_billing\_account\_id) | Optional billing account id to demonstrate a billing-account-scoped export. Null by default: creating it needs Enterprise Agreement or Microsoft Customer Agreement billing permissions the CI principal does not have; the mocked tests cover it. | `string` | `null` | no |
| <a name="input_deployed_branch"></a> [deployed\_branch](#input\_deployed\_branch) | Git branch the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_branch. | `string` | `""` | no |
| <a name="input_deployed_repo"></a> [deployed\_repo](#input\_deployed\_repo) | Repository URL the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_repo. | `string` | `""` | no |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short Azure region code used in resource names (for example uks). | `string` | `"uks"` | no |
| <a name="input_management_group_id"></a> [management\_group\_id](#input\_management\_group\_id) | Optional management group resource id to demonstrate a management-group-scoped budget. Null by default: the CI principal is scoped to a subscription, not a management group; the mocked tests cover it. | `string` | `null` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Azure region slugs. | `map(string)` | <pre>{<br/>  "eus": "eastus",<br/>  "euw": "westeurope",<br/>  "uks": "uksouth",<br/>  "ukw": "ukwest"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_cost_anomaly_alert_ids"></a> [cost\_anomaly\_alert\_ids](#output\_cost\_anomaly\_alert\_ids) | The ids of the cost anomaly alerts. |
| <a name="output_cost_management_scheduled_action_ids"></a> [cost\_management\_scheduled\_action\_ids](#output\_cost\_management\_scheduled\_action\_ids) | The ids of the scheduled cost emails. |
| <a name="output_resource_group_budget_ids"></a> [resource\_group\_budget\_ids](#output\_resource\_group\_budget\_ids) | The ids of the resource group budgets. |
| <a name="output_resource_group_export_ids"></a> [resource\_group\_export\_ids](#output\_resource\_group\_export\_ids) | The ids of the resource group cost exports. |
| <a name="output_subscription_budget_ids"></a> [subscription\_budget\_ids](#output\_subscription\_budget\_ids) | The ids of the subscription budgets. |
| <a name="output_subscription_export_ids"></a> [subscription\_export\_ids](#output\_subscription\_export\_ids) | The ids of the subscription cost exports. |
| <a name="output_subscription_view_ids"></a> [subscription\_view\_ids](#output\_subscription\_view\_ids) | The ids of the saved subscription cost views. |
| <a name="output_tags"></a> [tags](#output\_tags) | The tags applied to the resources. |
<!-- END_TF_DOCS -->
