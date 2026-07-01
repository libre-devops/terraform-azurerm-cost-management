# Cost management guardrails: consumption budgets (subscription and resource group scope) plus cost
# anomaly alerts. Each set is a map(object) keyed by name, so the key is the resource name and the
# ids/notifications can be composed downstream. Budgets, notifications, and cost anomaly alerts are
# free metadata (no billable resources), so this module is cheap to run. time_period is ignored after
# create because Azure normalises the billing period start, which otherwise shows a perpetual diff.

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
