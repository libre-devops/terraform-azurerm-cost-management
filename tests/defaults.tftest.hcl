# Plan-time tests for the module. The azurerm provider is mocked, so no credentials, no
# features block, and no cloud calls are needed:
#   terraform init -backend=false && terraform test

mock_provider "azurerm" {}

variables {
  subscription_budgets = {
    "conbudg-ldo-uks-tst-001" = {
      subscription_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
      amount          = 500
      time_period     = { start_date = "2026-07-01T00:00:00Z" }
      notifications = {
        "actual-90" = {
          operator       = "GreaterThanOrEqualTo"
          threshold      = 90
          threshold_type = "Actual"
          contact_emails = ["platform@example.com"]
        }
      }
    }
  }
}

run "creates_subscription_budget_with_defaults" {
  command = plan

  assert {
    condition     = azurerm_consumption_budget_subscription.this["conbudg-ldo-uks-tst-001"].time_grain == "Monthly"
    error_message = "time_grain should default to Monthly."
  }

  assert {
    condition     = length(azurerm_consumption_budget_subscription.this["conbudg-ldo-uks-tst-001"].notification) == 1
    error_message = "The budget should have one notification from the notifications map."
  }
}

run "creates_all_three_scopes" {
  command = plan

  variables {
    resource_group_budgets = {
      "conbudg-ldo-uks-tst-002" = {
        resource_group_id = "/subscriptions/0000/resourceGroups/rg-ldo-uks-tst-001"
        amount            = 100
        time_period       = { start_date = "2026-07-01T00:00:00Z" }
        notifications = {
          "forecast-100" = {
            operator       = "GreaterThan"
            threshold      = 100
            threshold_type = "Forecasted"
            contact_roles  = ["Owner"]
          }
        }
        filter = {
          tags = [{ name = "Environment", values = ["prd"] }]
        }
      }
    }
    cost_anomaly_alerts = {
      "cmalert-ldo-uks-tst-001" = {
        display_name    = "Anomaly alert"
        email_subject   = "Cost anomaly detected"
        email_addresses = ["platform@example.com"]
      }
    }
  }

  assert {
    condition     = length(azurerm_consumption_budget_subscription.this) == 1 && length(azurerm_consumption_budget_resource_group.this) == 1 && length(azurerm_cost_anomaly_alert.this) == 1
    error_message = "One resource of each type should be created."
  }
}

run "rejects_budget_without_notification" {
  command = plan

  variables {
    subscription_budgets = {
      "bad" = {
        subscription_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
        amount          = 500
        time_period     = { start_date = "2026-07-01T00:00:00Z" }
        notifications   = {}
      }
    }
  }

  expect_failures = [var.subscription_budgets]
}

run "rejects_notification_without_contact" {
  command = plan

  variables {
    subscription_budgets = {
      "bad" = {
        subscription_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
        amount          = 500
        time_period     = { start_date = "2026-07-01T00:00:00Z" }
        notifications = {
          "no-contact" = {
            operator  = "GreaterThan"
            threshold = 90
          }
        }
      }
    }
  }

  expect_failures = [var.subscription_budgets]
}

run "rejects_invalid_operator" {
  command = plan

  variables {
    subscription_budgets = {
      "bad" = {
        subscription_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
        amount          = 500
        time_period     = { start_date = "2026-07-01T00:00:00Z" }
        notifications = {
          "bad-op" = {
            operator       = "MoreThan"
            threshold      = 90
            contact_emails = ["platform@example.com"]
          }
        }
      }
    }
  }

  expect_failures = [var.subscription_budgets]
}
