<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Cost Management

Consumption budgets (subscription and resource group scope) and cost anomaly alerts, to guardrail Azure spend.

[![CI](https://github.com/libre-devops/terraform-azurerm-cost-management/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-cost-management/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-cost-management?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-cost-management/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-cost-management)](./LICENSE)

---

## Overview

Cost guardrails in one module: consumption budgets at **management group, subscription, and resource
group** scope, cost anomaly alerts, recurring **cost exports** to a storage container (billing
account, subscription, and resource group scope), saved **cost views**, and **scheduled actions**
that email a view on a cadence, each a `map(object)` keyed by name. Budgets take one or more
threshold notifications (actual or forecasted) that email people, action groups, or roles (emails
only at management group scope), and an optional dimension/tag filter to scope the budget. A
scheduled action references a view created in the same call by key (`subscription_view_key` /
`resource_group_view_key`) or an existing view by `view_id`. These are **free metadata resources**
(the only billable piece is the export destination storage), so the module is cheap to run.
`time_period` is ignored after create because Azure normalises the billing period start, which would
otherwise show a perpetual diff. Export recurrence must start in the future when the export is
created; derive the date from `timestamp()` as the complete example does.

Three live-caught platform rules to know about (each probed against the real API):

- The **destination storage account's subscription must have the `Microsoft.CostManagementExports`
  resource provider registered** or export creation fails with a 400
  (`az provider register --namespace Microsoft.CostManagementExports`, one-time, or list it in the
  provider's `resource_providers_to_register` as the complete example does). Propagation into
  the exports service's authorization cache can take the better part of an hour after registration
  shows Registered, so a first create attempt shortly after registering may still 400.
- **A firewalled destination account does not work from Terraform yet.** The azurerm export
  resources use an Exports API older than 2023-08-01, and only 2023-08-01+ can deliver to an account
  with `default_action = Deny` (the newer flow gives the export a system-assigned identity with a
  scoped Storage Blob Data Contributor grant; the AzureServices bypass alone is not honoured by the
  older API). Until the provider adopts the newer API, either leave the destination account's public
  network reach on (data access still needs Entra ID or a key, and the complete example documents
  this as its disposable-example exception) or create firewalled exports outside Terraform.
- **A non-Table view must carry exactly three pivots**: leave `pivots` empty and the module supplies
  the portal's standard three (ServiceName, ResourceGroupName, ResourceLocation), or set exactly
  three yourself.

## Usage

```hcl
module "cost_management" {
  source  = "libre-devops/cost-management/azurerm"
  version = "~> 5.0"

  subscription_budgets = {
    "conbudg-ldo-uks-prd-001" = {
      subscription_id = data.azurerm_subscription.current.id
      amount          = 1000
      time_period     = { start_date = "2026-07-01T00:00:00Z" }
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
```

## Examples

- [`examples/minimal`](./examples/minimal) - a single resource-group budget (on an rg created by the
  `rg` module) with one actual-spend notification.
- [`examples/complete`](./examples/complete) - budgets at every scope, a cost anomaly alert, cost
  exports into a private storage container (composed from the `storage-account` module), saved cost
  views at both scopes, and a scheduled monthly email of the subscription view. The management group
  budget and billing account export are gated behind variables (the CI principal holds neither
  management-group nor billing-account permissions); the mocked tests cover both.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `budget_notifies_somebody` | `azurerm_consumption_budget_subscription` | Set enabled to true in at least one notification, or the budget tells nobody when spending reaches a threshold. Ignore this while the budget is silenced on purpose. |
| `budget_notifies_somebody` | `azurerm_consumption_budget_resource_group` | Set enabled to true in at least one notification, or the budget tells nobody when spending reaches a threshold. Ignore this while the budget is silenced on purpose. |
| `budget_notifies_somebody` | `azurerm_consumption_budget_management_group` | Set enabled to true in at least one notification, or the budget tells nobody when spending reaches a threshold. Ignore this while the budget is silenced on purpose. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just plan`, `just apply`, `just destroy`, `just e2e`, `just test`, `just policy` (the Terraform
policies and their tests; needs tfpolicy), and `just docs` (the plan/apply/destroy recipes mirror
the action, including the storage firewall dance; `just e2e` applies an example then always
destroys it, defaulting to `minimal`, so nothing is left running). Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Where the finding is out of this module's
scope, point the justification at the Libre DevOps module that does address it (for example the
private-endpoint module). Both the file and this table are reviewed in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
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

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [azurerm_billing_account_cost_management_export.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/billing_account_cost_management_export) | resource |
| [azurerm_consumption_budget_management_group.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/consumption_budget_management_group) | resource |
| [azurerm_consumption_budget_resource_group.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/consumption_budget_resource_group) | resource |
| [azurerm_consumption_budget_subscription.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/consumption_budget_subscription) | resource |
| [azurerm_cost_anomaly_alert.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cost_anomaly_alert) | resource |
| [azurerm_cost_management_scheduled_action.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cost_management_scheduled_action) | resource |
| [azurerm_resource_group_cost_management_export.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/resource_group_cost_management_export) | resource |
| [azurerm_resource_group_cost_management_view.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/resource_group_cost_management_view) | resource |
| [azurerm_subscription_cost_management_export.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/subscription_cost_management_export) | resource |
| [azurerm_subscription_cost_management_view.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/subscription_cost_management_view) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_billing_account_exports"></a> [billing\_account\_exports](#input\_billing\_account\_exports) | Billing-account-scoped cost exports, keyed by export name. Writes a recurring CSV of cost data to a storage container (storage\_container\_id is the container resource id). Needs billing-account permissions (Enterprise Agreement or Microsoft Customer Agreement), so most CI principals cannot apply it; gate it accordingly. | <pre>map(object({<br/>    billing_account_id           = string<br/>    storage_container_id         = string<br/>    root_folder_path             = optional(string, "cost-exports")<br/>    recurrence_type              = optional(string, "Monthly")<br/>    recurrence_period_start_date = string<br/>    recurrence_period_end_date   = string<br/>    active                       = optional(bool, true)<br/>    file_format                  = optional(string, "Csv")<br/>    export_type                  = optional(string, "Usage")<br/>    time_frame                   = optional(string, "MonthToDate")<br/>  }))</pre> | `{}` | no |
| <a name="input_cost_anomaly_alerts"></a> [cost\_anomaly\_alerts](#input\_cost\_anomaly\_alerts) | Cost anomaly alerts, keyed by alert name. Sends an email when Azure detects anomalous spend. subscription\_id (full subscription resource id) is optional and defaults to the provider's subscription scope. | <pre>map(object({<br/>    display_name       = string<br/>    email_addresses    = list(string)<br/>    email_subject      = string<br/>    subscription_id    = optional(string)<br/>    message            = optional(string)<br/>    notification_email = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_cost_management_scheduled_actions"></a> [cost\_management\_scheduled\_actions](#input\_cost\_management\_scheduled\_actions) | Scheduled emails of a saved cost view, keyed by action name. Each action references exactly one view: subscription\_view\_key or resource\_group\_view\_key for a view created in this call, or view\_id for an existing view. start\_date and end\_date are RFC3339 timestamps. | <pre>map(object({<br/>    view_id                 = optional(string)<br/>    subscription_view_key   = optional(string)<br/>    resource_group_view_key = optional(string)<br/><br/>    display_name         = string<br/>    email_address_sender = string<br/>    email_addresses      = list(string)<br/>    email_subject        = string<br/>    message              = optional(string)<br/>    frequency            = optional(string, "Monthly")<br/>    start_date           = string<br/>    end_date             = string<br/>    day_of_month         = optional(number)<br/>    days_of_week         = optional(list(string), [])<br/>    hour_of_day          = optional(number)<br/>    weeks_of_month       = optional(list(string), [])<br/>  }))</pre> | `{}` | no |
| <a name="input_management_group_budgets"></a> [management\_group\_budgets](#input\_management\_group\_budgets) | Management-group-scoped consumption budgets, keyed by budget name. management\_group\_id is the full management group resource id. Management group budget notifications only support contact\_emails (no groups or roles). | <pre>map(object({<br/>    management_group_id = string<br/>    amount              = number<br/>    time_grain          = optional(string, "Monthly")<br/>    etag                = optional(string)<br/>    time_period = object({<br/>      start_date = string<br/>      end_date   = optional(string)<br/>    })<br/>    notifications = map(object({<br/>      operator       = string<br/>      threshold      = number<br/>      enabled        = optional(bool, true)<br/>      threshold_type = optional(string, "Actual")<br/>      contact_emails = list(string)<br/>    }))<br/>    filter = optional(object({<br/>      dimensions = optional(list(object({<br/>        name     = string<br/>        values   = list(string)<br/>        operator = optional(string, "In")<br/>      })), [])<br/>      tags = optional(list(object({<br/>        name     = string<br/>        values   = list(string)<br/>        operator = optional(string, "In")<br/>      })), [])<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_resource_group_budgets"></a> [resource\_group\_budgets](#input\_resource\_group\_budgets) | Resource-group-scoped consumption budgets, keyed by budget name. resource\_group\_id is the full resource group id (pass the rg module's ids output). Each budget needs at least one notification, and each notification needs at least one of contact\_emails, contact\_groups, or contact\_roles. | <pre>map(object({<br/>    resource_group_id = string<br/>    amount            = number<br/>    time_grain        = optional(string, "Monthly")<br/>    etag              = optional(string)<br/>    time_period = object({<br/>      start_date = string<br/>      end_date   = optional(string)<br/>    })<br/>    notifications = map(object({<br/>      operator       = string<br/>      threshold      = number<br/>      enabled        = optional(bool, true)<br/>      threshold_type = optional(string, "Actual")<br/>      contact_emails = optional(list(string), [])<br/>      contact_groups = optional(list(string), [])<br/>      contact_roles  = optional(list(string), [])<br/>    }))<br/>    filter = optional(object({<br/>      dimensions = optional(list(object({<br/>        name     = string<br/>        values   = list(string)<br/>        operator = optional(string, "In")<br/>      })), [])<br/>      tags = optional(list(object({<br/>        name     = string<br/>        values   = list(string)<br/>        operator = optional(string, "In")<br/>      })), [])<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_resource_group_exports"></a> [resource\_group\_exports](#input\_resource\_group\_exports) | Resource-group-scoped cost exports, keyed by export name. Writes a recurring CSV of the resource group's cost data to a storage container (storage\_container\_id is the container resource id). recurrence\_period\_start\_date must be in the future when created. | <pre>map(object({<br/>    resource_group_id            = string<br/>    storage_container_id         = string<br/>    root_folder_path             = optional(string, "cost-exports")<br/>    recurrence_type              = optional(string, "Monthly")<br/>    recurrence_period_start_date = string<br/>    recurrence_period_end_date   = string<br/>    active                       = optional(bool, true)<br/>    file_format                  = optional(string, "Csv")<br/>    export_type                  = optional(string, "Usage")<br/>    time_frame                   = optional(string, "MonthToDate")<br/>  }))</pre> | `{}` | no |
| <a name="input_resource_group_views"></a> [resource\_group\_views](#input\_resource\_group\_views) | Resource-group-scoped saved cost views, keyed by view name (letters and numbers only). Aggregations are keyed by aggregation name (for example totalCost). Feed a view's key to a scheduled action to email it on a cadence. | <pre>map(object({<br/>    resource_group_id = string<br/>    display_name      = string<br/>    chart_type        = optional(string, "StackedColumn")<br/>    accumulated       = optional(bool, false)<br/>    report_type       = optional(string, "Usage")<br/>    timeframe         = optional(string, "MonthToDate")<br/>    dataset = optional(object({<br/>      granularity = optional(string, "Monthly")<br/>      aggregations = optional(map(object({<br/>        column_name = string<br/>      })), { totalCost = { column_name = "Cost" } })<br/>      groupings = optional(list(object({<br/>        type = string<br/>        name = string<br/>      })), [])<br/>      sortings = optional(list(object({<br/>        direction = string<br/>        name      = string<br/>      })), [])<br/>    }), {})<br/>    kpis = optional(list(object({<br/>      type = string<br/>    })), [])<br/>    pivots = optional(list(object({<br/>      type = string<br/>      name = string<br/>    })), [])<br/>  }))</pre> | `{}` | no |
| <a name="input_subscription_budgets"></a> [subscription\_budgets](#input\_subscription\_budgets) | Subscription-scoped consumption budgets, keyed by budget name. subscription\_id is the full subscription resource id (/subscriptions/<id>). Each budget needs at least one notification, and each notification needs at least one of contact\_emails, contact\_groups, or contact\_roles. | <pre>map(object({<br/>    subscription_id = string<br/>    amount          = number<br/>    time_grain      = optional(string, "Monthly")<br/>    etag            = optional(string)<br/>    time_period = object({<br/>      start_date = string<br/>      end_date   = optional(string)<br/>    })<br/>    notifications = map(object({<br/>      operator       = string<br/>      threshold      = number<br/>      enabled        = optional(bool, true)<br/>      threshold_type = optional(string, "Actual")<br/>      contact_emails = optional(list(string), [])<br/>      contact_groups = optional(list(string), [])<br/>      contact_roles  = optional(list(string), [])<br/>    }))<br/>    filter = optional(object({<br/>      dimensions = optional(list(object({<br/>        name     = string<br/>        values   = list(string)<br/>        operator = optional(string, "In")<br/>      })), [])<br/>      tags = optional(list(object({<br/>        name     = string<br/>        values   = list(string)<br/>        operator = optional(string, "In")<br/>      })), [])<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_subscription_exports"></a> [subscription\_exports](#input\_subscription\_exports) | Subscription-scoped cost exports, keyed by export name. Writes a recurring CSV of the subscription's cost data to a storage container (storage\_container\_id is the container resource id). recurrence\_period\_start\_date must be in the future when created. | <pre>map(object({<br/>    subscription_id              = string<br/>    storage_container_id         = string<br/>    root_folder_path             = optional(string, "cost-exports")<br/>    recurrence_type              = optional(string, "Monthly")<br/>    recurrence_period_start_date = string<br/>    recurrence_period_end_date   = string<br/>    active                       = optional(bool, true)<br/>    file_format                  = optional(string, "Csv")<br/>    export_type                  = optional(string, "Usage")<br/>    time_frame                   = optional(string, "MonthToDate")<br/>  }))</pre> | `{}` | no |
| <a name="input_subscription_views"></a> [subscription\_views](#input\_subscription\_views) | Subscription-scoped saved cost views, keyed by view name (letters and numbers only). Aggregations are keyed by aggregation name (for example totalCost). Feed a view's key to a scheduled action to email it on a cadence. | <pre>map(object({<br/>    subscription_id = string<br/>    display_name    = string<br/>    chart_type      = optional(string, "StackedColumn")<br/>    accumulated     = optional(bool, false)<br/>    report_type     = optional(string, "Usage")<br/>    timeframe       = optional(string, "MonthToDate")<br/>    dataset = optional(object({<br/>      granularity = optional(string, "Monthly")<br/>      aggregations = optional(map(object({<br/>        column_name = string<br/>      })), { totalCost = { column_name = "Cost" } })<br/>      groupings = optional(list(object({<br/>        type = string<br/>        name = string<br/>      })), [])<br/>      sortings = optional(list(object({<br/>        direction = string<br/>        name      = string<br/>      })), [])<br/>    }), {})<br/>    kpis = optional(list(object({<br/>      type = string<br/>    })), [])<br/>    pivots = optional(list(object({<br/>      type = string<br/>      name = string<br/>    })), [])<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_billing_account_export_ids"></a> [billing\_account\_export\_ids](#output\_billing\_account\_export\_ids) | Map of billing account export name to its id. |
| <a name="output_cost_anomaly_alert_ids"></a> [cost\_anomaly\_alert\_ids](#output\_cost\_anomaly\_alert\_ids) | Map of cost anomaly alert name to its id. |
| <a name="output_cost_anomaly_alerts"></a> [cost\_anomaly\_alerts](#output\_cost\_anomaly\_alerts) | The full azurerm\_cost\_anomaly\_alert resources, keyed by name. |
| <a name="output_cost_management_scheduled_action_ids"></a> [cost\_management\_scheduled\_action\_ids](#output\_cost\_management\_scheduled\_action\_ids) | Map of scheduled action name to its id. |
| <a name="output_management_group_budget_ids"></a> [management\_group\_budget\_ids](#output\_management\_group\_budget\_ids) | Map of management group budget name to its id. |
| <a name="output_management_group_budgets"></a> [management\_group\_budgets](#output\_management\_group\_budgets) | The full azurerm\_consumption\_budget\_management\_group resources, keyed by name. |
| <a name="output_resource_group_budget_ids"></a> [resource\_group\_budget\_ids](#output\_resource\_group\_budget\_ids) | Map of resource group budget name to its id. |
| <a name="output_resource_group_budgets"></a> [resource\_group\_budgets](#output\_resource\_group\_budgets) | The full azurerm\_consumption\_budget\_resource\_group resources, keyed by name. |
| <a name="output_resource_group_export_ids"></a> [resource\_group\_export\_ids](#output\_resource\_group\_export\_ids) | Map of resource group export name to its id. |
| <a name="output_resource_group_view_ids"></a> [resource\_group\_view\_ids](#output\_resource\_group\_view\_ids) | Map of resource group view name to its id. |
| <a name="output_subscription_budget_ids"></a> [subscription\_budget\_ids](#output\_subscription\_budget\_ids) | Map of subscription budget name to its id. |
| <a name="output_subscription_budgets"></a> [subscription\_budgets](#output\_subscription\_budgets) | The full azurerm\_consumption\_budget\_subscription resources, keyed by name. |
| <a name="output_subscription_export_ids"></a> [subscription\_export\_ids](#output\_subscription\_export\_ids) | Map of subscription export name to its id. |
| <a name="output_subscription_view_ids"></a> [subscription\_view\_ids](#output\_subscription\_view\_ids) | Map of subscription view name to its id. |
<!-- END_TF_DOCS -->
