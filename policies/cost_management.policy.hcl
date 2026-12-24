# A budget has to be able to tell somebody. In an HCP Terraform or Terraform Enterprise policy set these policies
# check every azurerm_consumption_budget_subscription, azurerm_consumption_budget_resource_group and
# azurerm_consumption_budget_management_group in a plan, whichever module or resource block it comes from.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_consumption_budget_subscription" "budget_notifies_somebody" {
  enforcement_level = "advisory"

  enforce {
    condition     = core::anytrue([for notification in attrs.notification : notification.enabled == true])
    error_message = "Set enabled to true in at least one notification, or the budget tells nobody when spending reaches a threshold. Ignore this while the budget is silenced on purpose."
  }
}

resource_policy "azurerm_consumption_budget_resource_group" "budget_notifies_somebody" {
  enforcement_level = "advisory"

  enforce {
    condition     = core::anytrue([for notification in attrs.notification : notification.enabled == true])
    error_message = "Set enabled to true in at least one notification, or the budget tells nobody when spending reaches a threshold. Ignore this while the budget is silenced on purpose."
  }
}

resource_policy "azurerm_consumption_budget_management_group" "budget_notifies_somebody" {
  enforcement_level = "advisory"

  enforce {
    condition     = core::anytrue([for notification in attrs.notification : notification.enabled == true])
    error_message = "Set enabled to true in at least one notification, or the budget tells nobody when spending reaches a threshold. Ignore this while the budget is silenced on purpose."
  }
}
