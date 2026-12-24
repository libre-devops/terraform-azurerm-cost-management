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
