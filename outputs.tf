output "billing_account_export_ids" {
  description = "Map of billing account export name to its id."
  value       = { for k, e in azurerm_billing_account_cost_management_export.this : k => e.id }
}

output "cost_anomaly_alert_ids" {
  description = "Map of cost anomaly alert name to its id."
  value       = { for k, a in azurerm_cost_anomaly_alert.this : k => a.id }
}

output "cost_anomaly_alerts" {
  description = "The full azurerm_cost_anomaly_alert resources, keyed by name."
  value       = azurerm_cost_anomaly_alert.this
}

output "cost_management_scheduled_action_ids" {
  description = "Map of scheduled action name to its id."
  value       = { for k, a in azurerm_cost_management_scheduled_action.this : k => a.id }
}

output "management_group_budget_ids" {
  description = "Map of management group budget name to its id."
  value       = { for k, b in azurerm_consumption_budget_management_group.this : k => b.id }
}

output "management_group_budgets" {
  description = "The full azurerm_consumption_budget_management_group resources, keyed by name."
  value       = azurerm_consumption_budget_management_group.this
}

output "resource_group_budget_ids" {
  description = "Map of resource group budget name to its id."
  value       = { for k, b in azurerm_consumption_budget_resource_group.this : k => b.id }
}

output "resource_group_budgets" {
  description = "The full azurerm_consumption_budget_resource_group resources, keyed by name."
  value       = azurerm_consumption_budget_resource_group.this
}

output "resource_group_export_ids" {
  description = "Map of resource group export name to its id."
  value       = { for k, e in azurerm_resource_group_cost_management_export.this : k => e.id }
}

output "resource_group_view_ids" {
  description = "Map of resource group view name to its id."
  value       = { for k, v in azurerm_resource_group_cost_management_view.this : k => v.id }
}

output "subscription_budget_ids" {
  description = "Map of subscription budget name to its id."
  value       = { for k, b in azurerm_consumption_budget_subscription.this : k => b.id }
}

output "subscription_budgets" {
  description = "The full azurerm_consumption_budget_subscription resources, keyed by name."
  value       = azurerm_consumption_budget_subscription.this
}

output "subscription_export_ids" {
  description = "Map of subscription export name to its id."
  value       = { for k, e in azurerm_subscription_cost_management_export.this : k => e.id }
}

output "subscription_view_ids" {
  description = "Map of subscription view name to its id."
  value       = { for k, v in azurerm_subscription_cost_management_view.this : k => v.id }
}
