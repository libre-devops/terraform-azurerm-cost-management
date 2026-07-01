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

Cost guardrails in one module: subscription-scoped consumption budgets, resource-group-scoped
consumption budgets, and cost anomaly alerts, each a `map(object)` keyed by name. Budgets take one or
more threshold notifications (actual or forecasted) that email people, action groups, or roles, and an
optional dimension/tag filter to scope the budget. These are **free metadata resources** (no billable
infrastructure), so the module is cheap to run. `time_period` is ignored after create because Azure
normalises the billing period start, which would otherwise show a perpetual diff.

## Usage

```hcl
module "cost_management" {
  source  = "libre-devops/cost-management/azurerm"
  version = "~> 4.0"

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
- [`examples/complete`](./examples/complete) - a subscription budget (multiple notifications and a tag
  filter), a resource-group budget, and a cost anomaly alert.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just plan`, `just apply`, `just destroy`, `just e2e`, `just test`, and `just docs` (the
plan/apply/destroy recipes mirror the action, including the storage firewall dance; `just e2e`
applies an example then always destroys it, defaulting to `minimal`, so nothing is left running).
Releasing is also `just`:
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
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0, < 2.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 4.0.0, < 5.0.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 4.0.0, < 5.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [azurerm_consumption_budget_resource_group.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/consumption_budget_resource_group) | resource |
| [azurerm_consumption_budget_subscription.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/consumption_budget_subscription) | resource |
| [azurerm_cost_anomaly_alert.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cost_anomaly_alert) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_cost_anomaly_alerts"></a> [cost\_anomaly\_alerts](#input\_cost\_anomaly\_alerts) | Cost anomaly alerts, keyed by alert name. Sends an email when Azure detects anomalous spend. subscription\_id (full subscription resource id) is optional and defaults to the provider's subscription scope. | <pre>map(object({<br/>    display_name       = string<br/>    email_addresses    = list(string)<br/>    email_subject      = string<br/>    subscription_id    = optional(string)<br/>    message            = optional(string)<br/>    notification_email = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_resource_group_budgets"></a> [resource\_group\_budgets](#input\_resource\_group\_budgets) | Resource-group-scoped consumption budgets, keyed by budget name. resource\_group\_id is the full resource group id (pass the rg module's ids output). Each budget needs at least one notification, and each notification needs at least one of contact\_emails, contact\_groups, or contact\_roles. | <pre>map(object({<br/>    resource_group_id = string<br/>    amount            = number<br/>    time_grain        = optional(string, "Monthly")<br/>    etag              = optional(string)<br/>    time_period = object({<br/>      start_date = string<br/>      end_date   = optional(string)<br/>    })<br/>    notifications = map(object({<br/>      operator       = string<br/>      threshold      = number<br/>      enabled        = optional(bool, true)<br/>      threshold_type = optional(string, "Actual")<br/>      contact_emails = optional(list(string), [])<br/>      contact_groups = optional(list(string), [])<br/>      contact_roles  = optional(list(string), [])<br/>    }))<br/>    filter = optional(object({<br/>      dimensions = optional(list(object({<br/>        name     = string<br/>        values   = list(string)<br/>        operator = optional(string, "In")<br/>      })), [])<br/>      tags = optional(list(object({<br/>        name     = string<br/>        values   = list(string)<br/>        operator = optional(string, "In")<br/>      })), [])<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_subscription_budgets"></a> [subscription\_budgets](#input\_subscription\_budgets) | Subscription-scoped consumption budgets, keyed by budget name. subscription\_id is the full subscription resource id (/subscriptions/<id>). Each budget needs at least one notification, and each notification needs at least one of contact\_emails, contact\_groups, or contact\_roles. | <pre>map(object({<br/>    subscription_id = string<br/>    amount          = number<br/>    time_grain      = optional(string, "Monthly")<br/>    etag            = optional(string)<br/>    time_period = object({<br/>      start_date = string<br/>      end_date   = optional(string)<br/>    })<br/>    notifications = map(object({<br/>      operator       = string<br/>      threshold      = number<br/>      enabled        = optional(bool, true)<br/>      threshold_type = optional(string, "Actual")<br/>      contact_emails = optional(list(string), [])<br/>      contact_groups = optional(list(string), [])<br/>      contact_roles  = optional(list(string), [])<br/>    }))<br/>    filter = optional(object({<br/>      dimensions = optional(list(object({<br/>        name     = string<br/>        values   = list(string)<br/>        operator = optional(string, "In")<br/>      })), [])<br/>      tags = optional(list(object({<br/>        name     = string<br/>        values   = list(string)<br/>        operator = optional(string, "In")<br/>      })), [])<br/>    }))<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_cost_anomaly_alert_ids"></a> [cost\_anomaly\_alert\_ids](#output\_cost\_anomaly\_alert\_ids) | Map of cost anomaly alert name to its id. |
| <a name="output_cost_anomaly_alerts"></a> [cost\_anomaly\_alerts](#output\_cost\_anomaly\_alerts) | The full azurerm\_cost\_anomaly\_alert resources, keyed by name. |
| <a name="output_resource_group_budget_ids"></a> [resource\_group\_budget\_ids](#output\_resource\_group\_budget\_ids) | Map of resource group budget name to its id. |
| <a name="output_resource_group_budgets"></a> [resource\_group\_budgets](#output\_resource\_group\_budgets) | The full azurerm\_consumption\_budget\_resource\_group resources, keyed by name. |
| <a name="output_subscription_budget_ids"></a> [subscription\_budget\_ids](#output\_subscription\_budget\_ids) | Map of subscription budget name to its id. |
| <a name="output_subscription_budgets"></a> [subscription\_budgets](#output\_subscription\_budgets) | The full azurerm\_consumption\_budget\_subscription resources, keyed by name. |
<!-- END_TF_DOCS -->
