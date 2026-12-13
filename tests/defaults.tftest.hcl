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

run "creates_exports_views_and_scheduled_action" {
  command = plan

  variables {
    subscription_exports = {
      "cmexportldoukstst001" = {
        subscription_id              = "/subscriptions/00000000-0000-0000-0000-000000000000"
        storage_container_id         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001/blobServices/default/containers/cost-exports"
        recurrence_period_start_date = "2026-08-01T00:00:00Z"
        recurrence_period_end_date   = "2027-08-01T00:00:00Z"
      }
    }
    resource_group_exports = {
      "cmexportldoukstst002" = {
        resource_group_id            = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        storage_container_id         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001/blobServices/default/containers/cost-exports"
        recurrence_period_start_date = "2026-08-01T00:00:00Z"
        recurrence_period_end_date   = "2027-08-01T00:00:00Z"
        export_type                  = "ActualCost"
        time_frame                   = "WeekToDate"
        recurrence_type              = "Weekly"
      }
    }
    billing_account_exports = {
      "cmexportldoukstst003" = {
        billing_account_id           = "/providers/Microsoft.Billing/billingAccounts/12345678"
        storage_container_id         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001/blobServices/default/containers/cost-exports"
        recurrence_period_start_date = "2026-08-01T00:00:00Z"
        recurrence_period_end_date   = "2027-08-01T00:00:00Z"
      }
    }
    subscription_views = {
      "cmviewldoukstst001" = {
        subscription_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
        display_name    = "Monthly service cost"
        dataset = {
          granularity = "Monthly"
          groupings   = [{ type = "Dimension", name = "ServiceName" }]
        }
        kpis = [{ type = "Forecast" }]
        pivots = [
          { type = "Dimension", name = "ServiceName" },
          { type = "Dimension", name = "ResourceGroupName" },
          { type = "Dimension", name = "ResourceLocation" },
        ]
      }
    }
    resource_group_views = {
      "cmviewldoukstst002" = {
        resource_group_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001"
        display_name      = "Resource group cost"
      }
    }
    cost_management_scheduled_actions = {
      "cmsaldoukstst001" = {
        subscription_view_key = "cmviewldoukstst001"
        display_name          = "Monthly cost email"
        email_address_sender  = "platform@example.com"
        email_addresses       = ["finops@example.com"]
        email_subject         = "Monthly cost report"
        start_date            = "2026-08-01T00:00:00Z"
        end_date              = "2027-08-01T00:00:00Z"
      }
    }
  }

  assert {
    condition     = length(azurerm_subscription_cost_management_export.this) == 1 && length(azurerm_resource_group_cost_management_export.this) == 1 && length(azurerm_billing_account_cost_management_export.this) == 1
    error_message = "One export of each scope should be created."
  }

  assert {
    condition     = azurerm_subscription_cost_management_export.this["cmexportldoukstst001"].recurrence_type == "Monthly" && azurerm_subscription_cost_management_export.this["cmexportldoukstst001"].file_format == "Csv"
    error_message = "Export recurrence and file format should default to Monthly Csv."
  }

  assert {
    condition     = one(azurerm_subscription_cost_management_view.this["cmviewldoukstst001"].dataset).aggregation == toset([{ name = "totalCost", column_name = "Cost" }])
    error_message = "The view should default to a totalCost aggregation of the Cost column."
  }

  assert {
    condition     = length(azurerm_resource_group_cost_management_view.this) == 1
    error_message = "The resource group view should be created."
  }

  assert {
    condition     = azurerm_cost_management_scheduled_action.this["cmsaldoukstst001"].frequency == "Monthly"
    error_message = "Scheduled action frequency should default to Monthly."
  }
}

run "creates_management_group_budget" {
  command = plan

  variables {
    management_group_budgets = {
      "conbudg-ldo-mg-tst-001" = {
        management_group_id = "/providers/Microsoft.Management/managementGroups/mg-ldo-platform"
        amount              = 5000
        time_period         = { start_date = "2026-08-01T00:00:00Z" }
        notifications = {
          "actual-90" = {
            operator       = "GreaterThanOrEqualTo"
            threshold      = 90
            contact_emails = ["platform@example.com"]
          }
        }
      }
    }
  }

  assert {
    condition     = azurerm_consumption_budget_management_group.this["conbudg-ldo-mg-tst-001"].time_grain == "Monthly"
    error_message = "Management group budget time_grain should default to Monthly."
  }
}

run "rejects_management_group_budget_with_bad_id" {
  command = plan

  variables {
    management_group_budgets = {
      "bad" = {
        management_group_id = "mg-ldo-platform"
        amount              = 5000
        time_period         = { start_date = "2026-08-01T00:00:00Z" }
        notifications = {
          "actual-90" = {
            operator       = "GreaterThanOrEqualTo"
            threshold      = 90
            contact_emails = ["platform@example.com"]
          }
        }
      }
    }
  }

  expect_failures = [var.management_group_budgets]
}

run "rejects_export_with_bad_container_id" {
  command = plan

  variables {
    subscription_exports = {
      "bad" = {
        subscription_id              = "/subscriptions/00000000-0000-0000-0000-000000000000"
        storage_container_id         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001"
        recurrence_period_start_date = "2026-08-01T00:00:00Z"
        recurrence_period_end_date   = "2027-08-01T00:00:00Z"
      }
    }
  }

  expect_failures = [var.subscription_exports]
}

run "rejects_export_with_invalid_time_frame" {
  command = plan

  variables {
    subscription_exports = {
      "bad" = {
        subscription_id              = "/subscriptions/00000000-0000-0000-0000-000000000000"
        storage_container_id         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Storage/storageAccounts/stldoukstst001/blobServices/default/containers/cost-exports"
        recurrence_period_start_date = "2026-08-01T00:00:00Z"
        recurrence_period_end_date   = "2027-08-01T00:00:00Z"
        time_frame                   = "Yearly"
      }
    }
  }

  expect_failures = [var.subscription_exports]
}

run "rejects_view_with_invalid_chart_type" {
  command = plan

  variables {
    subscription_views = {
      "bad" = {
        subscription_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
        display_name    = "Bad chart"
        chart_type      = "Pie"
      }
    }
  }

  expect_failures = [var.subscription_views]
}

run "rejects_view_with_too_many_pivots" {
  command = plan

  variables {
    subscription_views = {
      "bad" = {
        subscription_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
        display_name    = "Too many pivots"
        pivots = [
          { type = "Dimension", name = "ServiceName" },
          { type = "Dimension", name = "ResourceGroupName" },
          { type = "Dimension", name = "ResourceLocation" },
          { type = "TagKey", name = "Environment" },
        ]
      }
    }
  }

  expect_failures = [var.subscription_views]
}

run "rejects_scheduled_action_without_view_reference" {
  command = plan

  variables {
    cost_management_scheduled_actions = {
      "bad" = {
        display_name         = "No view"
        email_address_sender = "platform@example.com"
        email_addresses      = ["finops@example.com"]
        email_subject        = "Report"
        start_date           = "2026-08-01T00:00:00Z"
        end_date             = "2027-08-01T00:00:00Z"
      }
    }
  }

  expect_failures = [var.cost_management_scheduled_actions]
}

run "rejects_scheduled_action_with_unknown_view_key" {
  command = plan

  variables {
    cost_management_scheduled_actions = {
      "bad" = {
        subscription_view_key = "cmview-does-not-exist"
        display_name          = "Unknown view"
        email_address_sender  = "platform@example.com"
        email_addresses       = ["finops@example.com"]
        email_subject         = "Report"
        start_date            = "2026-08-01T00:00:00Z"
        end_date              = "2027-08-01T00:00:00Z"
      }
    }
  }

  expect_failures = [var.cost_management_scheduled_actions]
}

run "rejects_scheduled_action_with_start_after_end" {
  command = plan

  variables {
    cost_management_scheduled_actions = {
      "bad" = {
        view_id              = "/subscriptions/00000000-0000-0000-0000-000000000000/providers/Microsoft.CostManagement/views/cmviewldoukstst001"
        display_name         = "Backwards dates"
        email_address_sender = "platform@example.com"
        email_addresses      = ["finops@example.com"]
        email_subject        = "Report"
        start_date           = "2027-08-01T00:00:00Z"
        end_date             = "2026-08-01T00:00:00Z"
      }
    }
  }

  expect_failures = [var.cost_management_scheduled_actions]
}

run "defaults_three_pivots_on_non_table_view" {
  command = plan

  variables {
    subscription_views = {
      "cmviewldoukstst003" = {
        subscription_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
        display_name    = "Defaulted pivots"
      }
    }
  }

  assert {
    condition     = length(azurerm_subscription_cost_management_view.this["cmviewldoukstst003"].pivot) == 3
    error_message = "A non-Table view with no pivots should get the module's default three (Azure requires exactly three)."
  }
}

run "rejects_non_table_view_with_two_pivots" {
  command = plan

  variables {
    subscription_views = {
      "bad" = {
        subscription_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
        display_name    = "Two pivots"
        pivots = [
          { type = "Dimension", name = "ServiceName" },
          { type = "Dimension", name = "ResourceGroupName" },
        ]
      }
    }
  }

  expect_failures = [var.subscription_views]
}

# azurerm 5 caps a cost anomaly alert's and a scheduled action's display_name at 25 characters and
# email_subject at 50, so a longer 4.x value fails the plan with the module's message.
run "rejects_anomaly_alert_display_name_over_25" {
  command = plan

  variables {
    cost_anomaly_alerts = {
      "bad" = {
        display_name    = "Subscription cost anomalies"
        email_subject   = "Cost anomaly detected"
        email_addresses = ["platform@example.com"]
      }
    }
  }

  expect_failures = [var.cost_anomaly_alerts]
}

run "rejects_anomaly_alert_email_subject_over_50" {
  command = plan

  variables {
    cost_anomaly_alerts = {
      "bad" = {
        display_name    = "Anomaly alert"
        email_subject   = "A cost anomaly was detected on the production subscription"
        email_addresses = ["platform@example.com"]
      }
    }
  }

  expect_failures = [var.cost_anomaly_alerts]
}

run "rejects_scheduled_action_display_name_over_25" {
  command = plan

  variables {
    cost_management_scheduled_actions = {
      "bad" = {
        view_id              = "/subscriptions/00000000-0000-0000-0000-000000000000/providers/Microsoft.CostManagement/views/cmviewldoukstst001"
        display_name         = "Monthly cost by service email"
        email_address_sender = "platform@example.com"
        email_addresses      = ["finops@example.com"]
        email_subject        = "Report"
        start_date           = "2026-08-01T00:00:00Z"
        end_date             = "2027-08-01T00:00:00Z"
      }
    }
  }

  expect_failures = [var.cost_management_scheduled_actions]
}

run "rejects_scheduled_action_email_subject_over_50" {
  command = plan

  variables {
    cost_management_scheduled_actions = {
      "bad" = {
        view_id              = "/subscriptions/00000000-0000-0000-0000-000000000000/providers/Microsoft.CostManagement/views/cmviewldoukstst001"
        display_name         = "Monthly cost email"
        email_address_sender = "platform@example.com"
        email_addresses      = ["finops@example.com"]
        email_subject        = "Monthly Azure cost report for the production subscription"
        start_date           = "2026-08-01T00:00:00Z"
        end_date             = "2027-08-01T00:00:00Z"
      }
    }
  }

  expect_failures = [var.cost_management_scheduled_actions]
}

run "accepts_names_at_the_azurerm_5_limits" {
  command = plan

  variables {
    cost_anomaly_alerts = {
      "cmalert-ldo-uks-tst-002" = {
        display_name    = "Subscription cost anomaly"
        email_subject   = "Cost anomaly detected on the platform subscription"
        email_addresses = ["platform@example.com"]
      }
    }
  }

  assert {
    condition     = azurerm_cost_anomaly_alert.this["cmalert-ldo-uks-tst-002"].display_name == "Subscription cost anomaly"
    error_message = "A 25 character display_name should be accepted."
  }

  assert {
    condition     = length(azurerm_cost_anomaly_alert.this["cmalert-ldo-uks-tst-002"].email_subject) == 50
    error_message = "A 50 character email_subject should be accepted."
  }
}
