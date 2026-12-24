policytest {
  targets = ["cost_management.policy.hcl"]
}

# What the module builds when only the required inputs are given.
resource "azurerm_consumption_budget_subscription" "module_defaults" {
  attrs = {
    notification = [{ enabled = true }]
  }
}

# One notification may be off, as long as another is on.
resource "azurerm_consumption_budget_subscription" "one_of_two_enabled" {
  attrs = {
    notification = [{ enabled = false }, { enabled = true }]
  }
}

resource "azurerm_consumption_budget_subscription" "silenced" {
  expect_failure = true
  attrs = {
    notification = [{ enabled = false }]
  }
}

resource "azurerm_consumption_budget_subscription" "no_notification" {
  expect_failure = true
  attrs = {
    notification = []
  }
}

# What the module builds when only the required inputs are given.
resource "azurerm_consumption_budget_resource_group" "module_defaults" {
  attrs = {
    notification = [{ enabled = true }]
  }
}

resource "azurerm_consumption_budget_resource_group" "one_of_two_enabled" {
  attrs = {
    notification = [{ enabled = false }, { enabled = true }]
  }
}

resource "azurerm_consumption_budget_resource_group" "silenced" {
  expect_failure = true
  attrs = {
    notification = [{ enabled = false }]
  }
}

resource "azurerm_consumption_budget_resource_group" "no_notification" {
  expect_failure = true
  attrs = {
    notification = []
  }
}

# What the module builds when only the required inputs are given.
resource "azurerm_consumption_budget_management_group" "module_defaults" {
  attrs = {
    notification = [{ enabled = true }]
  }
}

resource "azurerm_consumption_budget_management_group" "one_of_two_enabled" {
  attrs = {
    notification = [{ enabled = false }, { enabled = true }]
  }
}

resource "azurerm_consumption_budget_management_group" "silenced" {
  expect_failure = true
  attrs = {
    notification = [{ enabled = false }]
  }
}

resource "azurerm_consumption_budget_management_group" "no_notification" {
  expect_failure = true
  attrs = {
    notification = []
  }
}
