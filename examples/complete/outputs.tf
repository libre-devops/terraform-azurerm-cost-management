output "cost_anomaly_alert_ids" {
  description = "The ids of the cost anomaly alerts."
  value       = module.cost_management.cost_anomaly_alert_ids
}

output "cost_management_scheduled_action_ids" {
  description = "The ids of the scheduled cost emails."
  value       = module.cost_management.cost_management_scheduled_action_ids
}

output "resource_group_budget_ids" {
  description = "The ids of the resource group budgets."
  value       = module.cost_management.resource_group_budget_ids
}

output "resource_group_export_ids" {
  description = "The ids of the resource group cost exports."
  value       = module.cost_management.resource_group_export_ids
}

output "subscription_budget_ids" {
  description = "The ids of the subscription budgets."
  value       = module.cost_management.subscription_budget_ids
}

output "subscription_export_ids" {
  description = "The ids of the subscription cost exports."
  value       = module.cost_management.subscription_export_ids
}

output "subscription_view_ids" {
  description = "The ids of the saved subscription cost views."
  value       = module.cost_management.subscription_view_ids
}

output "tags" {
  description = "The tags applied to the resources."
  value       = module.tags.tags
}
