output "cost_anomaly_alert_ids" {
  description = "Map of cost anomaly alert name to its id."
  value       = { for k, a in azurerm_cost_anomaly_alert.this : k => a.id }
}

output "cost_anomaly_alerts" {
  description = "The full azurerm_cost_anomaly_alert resources, keyed by name."
  value       = azurerm_cost_anomaly_alert.this
}

output "resource_group_budget_ids" {
  description = "Map of resource group budget name to its id."
  value       = { for k, b in azurerm_consumption_budget_resource_group.this : k => b.id }
}

output "resource_group_budgets" {
  description = "The full azurerm_consumption_budget_resource_group resources, keyed by name."
  value       = azurerm_consumption_budget_resource_group.this
}

output "subscription_budget_ids" {
  description = "Map of subscription budget name to its id."
  value       = { for k, b in azurerm_consumption_budget_subscription.this : k => b.id }
}

output "subscription_budgets" {
  description = "The full azurerm_consumption_budget_subscription resources, keyed by name."
  value       = azurerm_consumption_budget_subscription.this
}
