# check blocks run after every plan and apply and emit a warning (without blocking) when an
# invariant is violated. They are the place to enforce module-wide consistency.

# The module does nothing if none of the collections are populated.
check "creates_something" {
  assert {
    condition = (
      length(var.management_group_budgets) > 0 ||
      length(var.subscription_budgets) > 0 ||
      length(var.resource_group_budgets) > 0 ||
      length(var.cost_anomaly_alerts) > 0 ||
      length(var.billing_account_exports) > 0 ||
      length(var.subscription_exports) > 0 ||
      length(var.resource_group_exports) > 0 ||
      length(var.subscription_views) > 0 ||
      length(var.resource_group_views) > 0 ||
      length(var.cost_management_scheduled_actions) > 0
    )
    error_message = "No budgets, anomaly alerts, exports, views, or scheduled actions were supplied, so this module creates nothing."
  }
}
