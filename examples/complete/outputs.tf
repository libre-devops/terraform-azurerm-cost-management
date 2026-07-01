output "cost_anomaly_alert_ids" {
  description = "The ids of the cost anomaly alerts."
  value       = module.cost_management.cost_anomaly_alert_ids
}

output "resource_group_budget_ids" {
  description = "The ids of the resource group budgets."
  value       = module.cost_management.resource_group_budget_ids
}

output "subscription_budget_ids" {
  description = "The ids of the subscription budgets."
  value       = module.cost_management.subscription_budget_ids
}

output "tags" {
  description = "The tags applied to the resources."
  value       = module.tags.tags
}
