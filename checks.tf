# check blocks run after every plan and apply and emit a warning (without blocking) when an
# invariant is violated. They are the place to enforce module-wide consistency.

# The module does nothing if none of the three collections are populated.
check "creates_something" {
  assert {
    condition     = length(var.subscription_budgets) > 0 || length(var.resource_group_budgets) > 0 || length(var.cost_anomaly_alerts) > 0
    error_message = "No subscription_budgets, resource_group_budgets, or cost_anomaly_alerts were supplied, so this module creates nothing."
  }
}
