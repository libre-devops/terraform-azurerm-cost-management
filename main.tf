# Cost management guardrails: consumption budgets (management group, subscription, and resource group
# scope), cost anomaly alerts, recurring cost exports to a storage container (billing account,
# subscription, and resource group scope), saved cost views, and scheduled actions that email a view
# on a cadence. Each set is a map(object) keyed by name, so the key is the resource name and the ids
# can be composed downstream. Everything here is free metadata (no billable resources beyond the
# export destination storage), so this module is cheap to run. Budget time_period is ignored after
# create because Azure normalises the billing period start, which otherwise shows a perpetual diff.

locals {
  # Azure requires EXACTLY three pivots on any non-Table cost view (caught live: a 400 "Non table
  # views should have three pivots" for anything else, including zero). When a caller leaves pivots
  # empty on a non-Table view, fall back to the portal's standard three.
  default_view_pivots = [
    { type = "Dimension", name = "ServiceName" },
    { type = "Dimension", name = "ResourceGroupName" },
    { type = "Dimension", name = "ResourceLocation" },
  ]
}

resource "azurerm_consumption_budget_subscription" "this" {
  for_each = var.subscription_budgets

  subscription_id = each.value.subscription_id
  name            = each.key
  amount          = each.value.amount
  time_grain      = each.value.time_grain
  etag            = each.value.etag

  time_period {
    start_date = each.value.time_period.start_date
    end_date   = each.value.time_period.end_date
  }

  dynamic "notification" {
    for_each = each.value.notifications

    content {
      enabled        = notification.value.enabled
      operator       = notification.value.operator
      threshold      = notification.value.threshold
      threshold_type = notification.value.threshold_type
      contact_emails = notification.value.contact_emails
      contact_groups = notification.value.contact_groups
      contact_roles  = notification.value.contact_roles
    }
  }

  dynamic "filter" {
    for_each = each.value.filter != null ? [each.value.filter] : []

    content {
      dynamic "dimension" {
        for_each = filter.value.dimensions

        content {
          name     = dimension.value.name
          operator = dimension.value.operator
          values   = dimension.value.values
        }
      }

      dynamic "tag" {
        for_each = filter.value.tags

        content {
          name     = tag.value.name
          operator = tag.value.operator
          values   = tag.value.values
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [time_period]
  }
}

resource "azurerm_consumption_budget_resource_group" "this" {
  for_each = var.resource_group_budgets

  resource_group_id = each.value.resource_group_id
  name              = each.key
  amount            = each.value.amount
  time_grain        = each.value.time_grain
  etag              = each.value.etag

  time_period {
    start_date = each.value.time_period.start_date
    end_date   = each.value.time_period.end_date
  }

  dynamic "notification" {
    for_each = each.value.notifications

    content {
      enabled        = notification.value.enabled
      operator       = notification.value.operator
      threshold      = notification.value.threshold
      threshold_type = notification.value.threshold_type
      contact_emails = notification.value.contact_emails
      contact_groups = notification.value.contact_groups
      contact_roles  = notification.value.contact_roles
    }
  }

  dynamic "filter" {
    for_each = each.value.filter != null ? [each.value.filter] : []

    content {
      dynamic "dimension" {
        for_each = filter.value.dimensions

        content {
          name     = dimension.value.name
          operator = dimension.value.operator
          values   = dimension.value.values
        }
      }

      dynamic "tag" {
        for_each = filter.value.tags

        content {
          name     = tag.value.name
          operator = tag.value.operator
          values   = tag.value.values
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [time_period]
  }
}

resource "azurerm_cost_anomaly_alert" "this" {
  for_each = var.cost_anomaly_alerts

  name               = each.key
  display_name       = each.value.display_name
  email_addresses    = each.value.email_addresses
  email_subject      = each.value.email_subject
  subscription_id    = each.value.subscription_id
  message            = each.value.message
  notification_email = each.value.notification_email
}

resource "azurerm_consumption_budget_management_group" "this" {
  for_each = var.management_group_budgets

  management_group_id = each.value.management_group_id
  name                = each.key
  amount              = each.value.amount
  time_grain          = each.value.time_grain
  etag                = each.value.etag

  time_period {
    start_date = each.value.time_period.start_date
    end_date   = each.value.time_period.end_date
  }

  dynamic "notification" {
    for_each = each.value.notifications

    content {
      enabled        = notification.value.enabled
      operator       = notification.value.operator
      threshold      = notification.value.threshold
      threshold_type = notification.value.threshold_type
      contact_emails = notification.value.contact_emails
    }
  }

  dynamic "filter" {
    for_each = each.value.filter != null ? [each.value.filter] : []

    content {
      dynamic "dimension" {
        for_each = filter.value.dimensions

        content {
          name     = dimension.value.name
          operator = dimension.value.operator
          values   = dimension.value.values
        }
      }

      dynamic "tag" {
        for_each = filter.value.tags

        content {
          name     = tag.value.name
          operator = tag.value.operator
          values   = tag.value.values
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [time_period]
  }
}

resource "azurerm_subscription_cost_management_export" "this" {
  for_each = var.subscription_exports

  subscription_id              = each.value.subscription_id
  name                         = each.key
  recurrence_type              = each.value.recurrence_type
  recurrence_period_start_date = each.value.recurrence_period_start_date
  recurrence_period_end_date   = each.value.recurrence_period_end_date
  active                       = each.value.active
  file_format                  = each.value.file_format

  export_data_options {
    type       = each.value.export_type
    time_frame = each.value.time_frame
  }

  export_data_storage_location {
    container_id     = each.value.storage_container_id
    root_folder_path = each.value.root_folder_path
  }
}

resource "azurerm_resource_group_cost_management_export" "this" {
  for_each = var.resource_group_exports

  resource_group_id            = each.value.resource_group_id
  name                         = each.key
  recurrence_type              = each.value.recurrence_type
  recurrence_period_start_date = each.value.recurrence_period_start_date
  recurrence_period_end_date   = each.value.recurrence_period_end_date
  active                       = each.value.active
  file_format                  = each.value.file_format

  export_data_options {
    type       = each.value.export_type
    time_frame = each.value.time_frame
  }

  export_data_storage_location {
    container_id     = each.value.storage_container_id
    root_folder_path = each.value.root_folder_path
  }
}

resource "azurerm_billing_account_cost_management_export" "this" {
  for_each = var.billing_account_exports

  billing_account_id           = each.value.billing_account_id
  name                         = each.key
  recurrence_type              = each.value.recurrence_type
  recurrence_period_start_date = each.value.recurrence_period_start_date
  recurrence_period_end_date   = each.value.recurrence_period_end_date
  active                       = each.value.active
  file_format                  = each.value.file_format

  export_data_options {
    type       = each.value.export_type
    time_frame = each.value.time_frame
  }

  export_data_storage_location {
    container_id     = each.value.storage_container_id
    root_folder_path = each.value.root_folder_path
  }
}

resource "azurerm_subscription_cost_management_view" "this" {
  for_each = var.subscription_views

  subscription_id = each.value.subscription_id
  name            = each.key
  display_name    = each.value.display_name
  chart_type      = each.value.chart_type
  accumulated     = each.value.accumulated
  report_type     = each.value.report_type
  timeframe       = each.value.timeframe

  dataset {
    granularity = each.value.dataset.granularity

    dynamic "aggregation" {
      for_each = each.value.dataset.aggregations

      content {
        name        = aggregation.key
        column_name = aggregation.value.column_name
      }
    }

    dynamic "grouping" {
      for_each = each.value.dataset.groupings

      content {
        type = grouping.value.type
        name = grouping.value.name
      }
    }

    dynamic "sorting" {
      for_each = each.value.dataset.sortings

      content {
        direction = sorting.value.direction
        name      = sorting.value.name
      }
    }
  }

  dynamic "kpi" {
    for_each = each.value.kpis

    content {
      type = kpi.value.type
    }
  }

  dynamic "pivot" {
    for_each = length(each.value.pivots) > 0 ? each.value.pivots : (each.value.chart_type == "Table" ? [] : local.default_view_pivots)

    content {
      type = pivot.value.type
      name = pivot.value.name
    }
  }
}

resource "azurerm_resource_group_cost_management_view" "this" {
  for_each = var.resource_group_views

  resource_group_id = each.value.resource_group_id
  name              = each.key
  display_name      = each.value.display_name
  chart_type        = each.value.chart_type
  accumulated       = each.value.accumulated
  report_type       = each.value.report_type
  timeframe         = each.value.timeframe

  dataset {
    granularity = each.value.dataset.granularity

    dynamic "aggregation" {
      for_each = each.value.dataset.aggregations

      content {
        name        = aggregation.key
        column_name = aggregation.value.column_name
      }
    }

    dynamic "grouping" {
      for_each = each.value.dataset.groupings

      content {
        type = grouping.value.type
        name = grouping.value.name
      }
    }

    dynamic "sorting" {
      for_each = each.value.dataset.sortings

      content {
        direction = sorting.value.direction
        name      = sorting.value.name
      }
    }
  }

  dynamic "kpi" {
    for_each = each.value.kpis

    content {
      type = kpi.value.type
    }
  }

  dynamic "pivot" {
    for_each = length(each.value.pivots) > 0 ? each.value.pivots : (each.value.chart_type == "Table" ? [] : local.default_view_pivots)

    content {
      type = pivot.value.type
      name = pivot.value.name
    }
  }
}

resource "azurerm_cost_management_scheduled_action" "this" {
  for_each = var.cost_management_scheduled_actions

  view_id = each.value.view_id != null ? each.value.view_id : (
    each.value.subscription_view_key != null ? azurerm_subscription_cost_management_view.this[each.value.subscription_view_key].id : azurerm_resource_group_cost_management_view.this[each.value.resource_group_view_key].id
  )

  name                 = each.key
  display_name         = each.value.display_name
  email_address_sender = each.value.email_address_sender
  email_addresses      = each.value.email_addresses
  email_subject        = each.value.email_subject
  message              = each.value.message
  frequency            = each.value.frequency
  start_date           = each.value.start_date
  end_date             = each.value.end_date
  day_of_month         = each.value.day_of_month
  days_of_week         = length(each.value.days_of_week) > 0 ? each.value.days_of_week : null
  hour_of_day          = each.value.hour_of_day
  weeks_of_month       = length(each.value.weeks_of_month) > 0 ? each.value.weeks_of_month : null
}
