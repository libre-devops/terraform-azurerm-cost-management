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
```

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0, < 2.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 4.0.0, < 5.0.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 4.0.0, < 5.0.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_cost_management"></a> [cost\_management](#module\_cost\_management) | ../../ | n/a |
| <a name="module_rg"></a> [rg](#module\_rg) | libre-devops/rg/azurerm | ~> 4.0 |
| <a name="module_tags"></a> [tags](#module\_tags) | libre-devops/tags/azurerm | ~> 4.0 |

## Resources

| Name | Type |
|------|------|
| [azurerm_subscription.current](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/subscription) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_deployed_branch"></a> [deployed\_branch](#input\_deployed\_branch) | Git branch the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_branch. | `string` | `""` | no |
| <a name="input_deployed_repo"></a> [deployed\_repo](#input\_deployed\_repo) | Repository URL the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_repo. | `string` | `""` | no |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short Azure region code used in resource names (for example uks). | `string` | `"uks"` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to Azure region slugs. | `map(string)` | <pre>{<br/>  "eus": "eastus",<br/>  "euw": "westeurope",<br/>  "uks": "uksouth",<br/>  "ukw": "ukwest"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_cost_anomaly_alert_ids"></a> [cost\_anomaly\_alert\_ids](#output\_cost\_anomaly\_alert\_ids) | The ids of the cost anomaly alerts. |
| <a name="output_resource_group_budget_ids"></a> [resource\_group\_budget\_ids](#output\_resource\_group\_budget\_ids) | The ids of the resource group budgets. |
| <a name="output_subscription_budget_ids"></a> [subscription\_budget\_ids](#output\_subscription\_budget\_ids) | The ids of the subscription budgets. |
| <a name="output_tags"></a> [tags](#output\_tags) | The tags applied to the resources. |
<!-- END_TF_DOCS -->
