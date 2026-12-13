variable "billing_account_exports" {
  description = "Billing-account-scoped cost exports, keyed by export name. Writes a recurring CSV of cost data to a storage container (storage_container_id is the container resource id). Needs billing-account permissions (Enterprise Agreement or Microsoft Customer Agreement), so most CI principals cannot apply it; gate it accordingly."
  type = map(object({
    billing_account_id           = string
    storage_container_id         = string
    root_folder_path             = optional(string, "cost-exports")
    recurrence_type              = optional(string, "Monthly")
    recurrence_period_start_date = string
    recurrence_period_end_date   = string
    active                       = optional(bool, true)
    file_format                  = optional(string, "Csv")
    export_type                  = optional(string, "Usage")
    time_frame                   = optional(string, "MonthToDate")
  }))
  default = {}

  validation {
    condition     = alltrue([for e in values(var.billing_account_exports) : contains(["Daily", "Weekly", "Monthly", "Annually"], e.recurrence_type)])
    error_message = "Each export recurrence_type must be one of Daily, Weekly, Monthly, or Annually."
  }

  validation {
    condition     = alltrue([for e in values(var.billing_account_exports) : e.file_format == "Csv"])
    error_message = "Csv is the only file_format Azure supports for cost exports."
  }

  validation {
    condition     = alltrue([for e in values(var.billing_account_exports) : contains(["Usage", "ActualCost", "AmortizedCost"], e.export_type)])
    error_message = "Each export_type must be one of Usage, ActualCost, or AmortizedCost."
  }

  validation {
    condition     = alltrue([for e in values(var.billing_account_exports) : contains(["Custom", "BillingMonthToDate", "TheLastBillingMonth", "TheLastMonth", "WeekToDate", "MonthToDate"], e.time_frame)])
    error_message = "Each time_frame must be one of Custom, BillingMonthToDate, TheLastBillingMonth, TheLastMonth, WeekToDate, or MonthToDate."
  }

  validation {
    condition     = alltrue([for e in values(var.billing_account_exports) : can(regex("/blobServices/default/containers/", e.storage_container_id))])
    error_message = "Each storage_container_id must be a container resource id (<storage account id>/blobServices/default/containers/<name>)."
  }
}

variable "cost_anomaly_alerts" {
  description = "Cost anomaly alerts, keyed by alert name. Sends an email when Azure detects anomalous spend. subscription_id (full subscription resource id) is optional and defaults to the provider's subscription scope."
  type = map(object({
    display_name       = string
    email_addresses    = list(string)
    email_subject      = string
    subscription_id    = optional(string)
    message            = optional(string)
    notification_email = optional(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for a in values(var.cost_anomaly_alerts) : length(a.email_addresses) > 0])
    error_message = "Each cost anomaly alert needs at least one email address."
  }

  # azurerm 5 caps display_name at 25 characters and email_subject at 50.
  validation {
    condition     = alltrue([for a in values(var.cost_anomaly_alerts) : length(a.display_name) <= 25])
    error_message = "Each cost anomaly alert display_name must be 25 characters or fewer (azurerm 5's limit)."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_anomaly_alerts) : length(a.email_subject) <= 50])
    error_message = "Each cost anomaly alert email_subject must be 50 characters or fewer (azurerm 5's limit)."
  }
}

variable "cost_management_scheduled_actions" {
  description = "Scheduled emails of a saved cost view, keyed by action name. Each action references exactly one view: subscription_view_key or resource_group_view_key for a view created in this call, or view_id for an existing view. start_date and end_date are RFC3339 timestamps."
  type = map(object({
    view_id                 = optional(string)
    subscription_view_key   = optional(string)
    resource_group_view_key = optional(string)

    display_name         = string
    email_address_sender = string
    email_addresses      = list(string)
    email_subject        = string
    message              = optional(string)
    frequency            = optional(string, "Monthly")
    start_date           = string
    end_date             = string
    day_of_month         = optional(number)
    days_of_week         = optional(list(string), [])
    hour_of_day          = optional(number)
    weeks_of_month       = optional(list(string), [])
  }))
  default = {}

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : length([for r in [a.view_id, a.subscription_view_key, a.resource_group_view_key] : r if r != null]) == 1])
    error_message = "Each scheduled action must set exactly one of view_id, subscription_view_key, or resource_group_view_key."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : a.subscription_view_key == null ? true : contains(keys(var.subscription_views), a.subscription_view_key)])
    error_message = "One or more scheduled actions reference a subscription_view_key that is not in subscription_views."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : a.resource_group_view_key == null ? true : contains(keys(var.resource_group_views), a.resource_group_view_key)])
    error_message = "One or more scheduled actions reference a resource_group_view_key that is not in resource_group_views."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : contains(["Daily", "Weekly", "Monthly"], a.frequency)])
    error_message = "Each scheduled action frequency must be Daily, Weekly, or Monthly."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : length(a.email_addresses) > 0])
    error_message = "Each scheduled action needs at least one email address."
  }

  # azurerm 5 caps display_name at 25 characters and email_subject at 50; the module allowed 70 before.
  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : length(a.display_name) <= 25])
    error_message = "Each scheduled action display_name must be 25 characters or fewer (azurerm 5's limit)."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : length(a.email_subject) <= 50])
    error_message = "Each scheduled action email_subject must be 50 characters or fewer (azurerm 5's limit)."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : try(timecmp(a.start_date, a.end_date) < 0, true)])
    error_message = "Each scheduled action start_date must be before end_date."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : a.hour_of_day == null ? true : (a.hour_of_day >= 0 && a.hour_of_day <= 23)])
    error_message = "hour_of_day must be between 0 and 23."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : a.day_of_month == null ? true : (a.day_of_month >= 1 && a.day_of_month <= 31)])
    error_message = "day_of_month must be between 1 and 31."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : alltrue([for d in a.days_of_week : contains(["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"], d)])])
    error_message = "days_of_week entries must be full English day names (Monday through Sunday)."
  }

  validation {
    condition     = alltrue([for a in values(var.cost_management_scheduled_actions) : alltrue([for w in a.weeks_of_month : contains(["First", "Second", "Third", "Fourth", "Last"], w)])])
    error_message = "weeks_of_month entries must be one of First, Second, Third, Fourth, or Last."
  }
}

variable "management_group_budgets" {
  description = "Management-group-scoped consumption budgets, keyed by budget name. management_group_id is the full management group resource id. Management group budget notifications only support contact_emails (no groups or roles)."
  type = map(object({
    management_group_id = string
    amount              = number
    time_grain          = optional(string, "Monthly")
    etag                = optional(string)
    time_period = object({
      start_date = string
      end_date   = optional(string)
    })
    notifications = map(object({
      operator       = string
      threshold      = number
      enabled        = optional(bool, true)
      threshold_type = optional(string, "Actual")
      contact_emails = list(string)
    }))
    filter = optional(object({
      dimensions = optional(list(object({
        name     = string
        values   = list(string)
        operator = optional(string, "In")
      })), [])
      tags = optional(list(object({
        name     = string
        values   = list(string)
        operator = optional(string, "In")
      })), [])
    }))
  }))
  default = {}

  validation {
    condition     = alltrue([for b in values(var.management_group_budgets) : can(regex("^/providers/Microsoft\\.Management/managementGroups/", b.management_group_id))])
    error_message = "Each management_group_id must be a management group resource id (/providers/Microsoft.Management/managementGroups/<name>)."
  }

  validation {
    condition     = alltrue([for b in values(var.management_group_budgets) : b.amount > 0])
    error_message = "Each management group budget amount must be greater than 0."
  }

  validation {
    condition     = alltrue([for b in values(var.management_group_budgets) : contains(["BillingMonth", "BillingQuarter", "BillingAnnual", "Monthly", "Quarterly", "Annually"], b.time_grain)])
    error_message = "Each management group budget time_grain must be one of BillingMonth, BillingQuarter, BillingAnnual, Monthly, Quarterly, or Annually."
  }

  validation {
    condition     = alltrue([for b in values(var.management_group_budgets) : length(b.notifications) > 0])
    error_message = "Each management group budget needs at least one notification."
  }

  validation {
    condition = alltrue([for b in values(var.management_group_budgets) : alltrue([
      for n in values(b.notifications) : contains(["EqualTo", "GreaterThan", "GreaterThanOrEqualTo"], n.operator)
    ])])
    error_message = "Each notification operator must be EqualTo, GreaterThan, or GreaterThanOrEqualTo."
  }

  validation {
    condition = alltrue([for b in values(var.management_group_budgets) : alltrue([
      for n in values(b.notifications) : contains(["Actual", "Forecasted"], n.threshold_type)
    ])])
    error_message = "Each notification threshold_type must be Actual or Forecasted."
  }

  validation {
    condition = alltrue([for b in values(var.management_group_budgets) : alltrue([
      for n in values(b.notifications) : length(n.contact_emails) > 0
    ])])
    error_message = "Each management group budget notification needs at least one contact email (groups and roles are not supported at this scope)."
  }
}

variable "resource_group_budgets" {
  description = "Resource-group-scoped consumption budgets, keyed by budget name. resource_group_id is the full resource group id (pass the rg module's ids output). Each budget needs at least one notification, and each notification needs at least one of contact_emails, contact_groups, or contact_roles."
  type = map(object({
    resource_group_id = string
    amount            = number
    time_grain        = optional(string, "Monthly")
    etag              = optional(string)
    time_period = object({
      start_date = string
      end_date   = optional(string)
    })
    notifications = map(object({
      operator       = string
      threshold      = number
      enabled        = optional(bool, true)
      threshold_type = optional(string, "Actual")
      contact_emails = optional(list(string), [])
      contact_groups = optional(list(string), [])
      contact_roles  = optional(list(string), [])
    }))
    filter = optional(object({
      dimensions = optional(list(object({
        name     = string
        values   = list(string)
        operator = optional(string, "In")
      })), [])
      tags = optional(list(object({
        name     = string
        values   = list(string)
        operator = optional(string, "In")
      })), [])
    }))
  }))
  default = {}

  validation {
    condition     = alltrue([for b in values(var.resource_group_budgets) : b.amount > 0])
    error_message = "Each resource group budget amount must be greater than 0."
  }

  validation {
    condition     = alltrue([for b in values(var.resource_group_budgets) : contains(["Monthly", "Quarterly", "Annually"], b.time_grain)])
    error_message = "Each resource group budget time_grain must be one of Monthly, Quarterly, or Annually."
  }

  validation {
    condition     = alltrue([for b in values(var.resource_group_budgets) : length(b.notifications) > 0])
    error_message = "Each resource group budget needs at least one notification."
  }

  validation {
    condition = alltrue([for b in values(var.resource_group_budgets) : alltrue([
      for n in values(b.notifications) : contains(["EqualTo", "GreaterThan", "GreaterThanOrEqualTo"], n.operator)
    ])])
    error_message = "Each notification operator must be EqualTo, GreaterThan, or GreaterThanOrEqualTo."
  }

  validation {
    condition = alltrue([for b in values(var.resource_group_budgets) : alltrue([
      for n in values(b.notifications) : contains(["Actual", "Forecasted"], n.threshold_type)
    ])])
    error_message = "Each notification threshold_type must be Actual or Forecasted."
  }

  validation {
    condition = alltrue([for b in values(var.resource_group_budgets) : alltrue([
      for n in values(b.notifications) : length(n.contact_emails) + length(n.contact_groups) + length(n.contact_roles) > 0
    ])])
    error_message = "Each notification needs at least one of contact_emails, contact_groups, or contact_roles."
  }
}

variable "resource_group_exports" {
  description = "Resource-group-scoped cost exports, keyed by export name. Writes a recurring CSV of the resource group's cost data to a storage container (storage_container_id is the container resource id). recurrence_period_start_date must be in the future when created."
  type = map(object({
    resource_group_id            = string
    storage_container_id         = string
    root_folder_path             = optional(string, "cost-exports")
    recurrence_type              = optional(string, "Monthly")
    recurrence_period_start_date = string
    recurrence_period_end_date   = string
    active                       = optional(bool, true)
    file_format                  = optional(string, "Csv")
    export_type                  = optional(string, "Usage")
    time_frame                   = optional(string, "MonthToDate")
  }))
  default = {}

  validation {
    condition     = alltrue([for e in values(var.resource_group_exports) : try(provider::azurerm::parse_resource_id(e.resource_group_id).resource_type, "") == "resourceGroups"])
    error_message = "Each resource_group_id must be a resource group id of the form /subscriptions/<sub>/resourceGroups/<name>."
  }

  validation {
    condition     = alltrue([for e in values(var.resource_group_exports) : contains(["Daily", "Weekly", "Monthly", "Annually"], e.recurrence_type)])
    error_message = "Each export recurrence_type must be one of Daily, Weekly, Monthly, or Annually."
  }

  validation {
    condition     = alltrue([for e in values(var.resource_group_exports) : e.file_format == "Csv"])
    error_message = "Csv is the only file_format Azure supports for cost exports."
  }

  validation {
    condition     = alltrue([for e in values(var.resource_group_exports) : contains(["Usage", "ActualCost", "AmortizedCost"], e.export_type)])
    error_message = "Each export_type must be one of Usage, ActualCost, or AmortizedCost."
  }

  validation {
    condition     = alltrue([for e in values(var.resource_group_exports) : contains(["Custom", "BillingMonthToDate", "TheLastBillingMonth", "TheLastMonth", "WeekToDate", "MonthToDate"], e.time_frame)])
    error_message = "Each time_frame must be one of Custom, BillingMonthToDate, TheLastBillingMonth, TheLastMonth, WeekToDate, or MonthToDate."
  }

  validation {
    condition     = alltrue([for e in values(var.resource_group_exports) : can(regex("/blobServices/default/containers/", e.storage_container_id))])
    error_message = "Each storage_container_id must be a container resource id (<storage account id>/blobServices/default/containers/<name>)."
  }
}

variable "resource_group_views" {
  description = "Resource-group-scoped saved cost views, keyed by view name (letters and numbers only). Aggregations are keyed by aggregation name (for example totalCost). Feed a view's key to a scheduled action to email it on a cadence."
  type = map(object({
    resource_group_id = string
    display_name      = string
    chart_type        = optional(string, "StackedColumn")
    accumulated       = optional(bool, false)
    report_type       = optional(string, "Usage")
    timeframe         = optional(string, "MonthToDate")
    dataset = optional(object({
      granularity = optional(string, "Monthly")
      aggregations = optional(map(object({
        column_name = string
      })), { totalCost = { column_name = "Cost" } })
      groupings = optional(list(object({
        type = string
        name = string
      })), [])
      sortings = optional(list(object({
        direction = string
        name      = string
      })), [])
    }), {})
    kpis = optional(list(object({
      type = string
    })), [])
    pivots = optional(list(object({
      type = string
      name = string
    })), [])
  }))
  default = {}

  validation {
    condition     = alltrue([for v in values(var.resource_group_views) : try(provider::azurerm::parse_resource_id(v.resource_group_id).resource_type, "") == "resourceGroups"])
    error_message = "Each resource_group_id must be a resource group id of the form /subscriptions/<sub>/resourceGroups/<name>."
  }

  validation {
    condition     = alltrue([for v in values(var.resource_group_views) : contains(["Area", "GroupedColumn", "Line", "StackedColumn", "Table"], v.chart_type)])
    error_message = "Each view chart_type must be one of Area, GroupedColumn, Line, StackedColumn, or Table."
  }

  validation {
    condition     = alltrue([for v in values(var.resource_group_views) : v.report_type == "Usage"])
    error_message = "Usage is the only report_type Azure supports for cost views."
  }

  validation {
    condition     = alltrue([for v in values(var.resource_group_views) : contains(["Custom", "MonthToDate", "WeekToDate", "YearToDate"], v.timeframe)])
    error_message = "Each view timeframe must be one of Custom, MonthToDate, WeekToDate, or YearToDate."
  }

  validation {
    condition     = alltrue([for v in values(var.resource_group_views) : contains(["Daily", "Monthly"], v.dataset.granularity)])
    error_message = "Each view dataset granularity must be Daily or Monthly."
  }

  validation {
    condition     = alltrue([for v in values(var.resource_group_views) : alltrue([for g in v.dataset.groupings : contains(["Dimension", "TagKey"], g.type)]) && alltrue([for p in v.pivots : contains(["Dimension", "TagKey"], p.type)])])
    error_message = "Grouping and pivot types must be Dimension or TagKey."
  }

  validation {
    condition     = alltrue([for v in values(var.resource_group_views) : alltrue([for s in v.dataset.sortings : contains(["Ascending", "Descending"], s.direction)])])
    error_message = "Sorting directions must be Ascending or Descending."
  }

  validation {
    condition     = alltrue([for v in values(var.resource_group_views) : alltrue([for k in v.kpis : contains(["Budget", "Forecast"], k.type)])])
    error_message = "KPI types must be Budget or Forecast."
  }

  validation {
    condition     = alltrue([for v in values(var.resource_group_views) : v.chart_type == "Table" ? length(v.pivots) <= 3 : contains([0, 3], length(v.pivots))])
    error_message = "Azure requires exactly three pivots on a non-Table view: leave pivots empty to get the module's default three (ServiceName, ResourceGroupName, ResourceLocation) or supply exactly three. Table views take up to three."
  }
}

variable "subscription_budgets" {
  description = "Subscription-scoped consumption budgets, keyed by budget name. subscription_id is the full subscription resource id (/subscriptions/<id>). Each budget needs at least one notification, and each notification needs at least one of contact_emails, contact_groups, or contact_roles."
  type = map(object({
    subscription_id = string
    amount          = number
    time_grain      = optional(string, "Monthly")
    etag            = optional(string)
    time_period = object({
      start_date = string
      end_date   = optional(string)
    })
    notifications = map(object({
      operator       = string
      threshold      = number
      enabled        = optional(bool, true)
      threshold_type = optional(string, "Actual")
      contact_emails = optional(list(string), [])
      contact_groups = optional(list(string), [])
      contact_roles  = optional(list(string), [])
    }))
    filter = optional(object({
      dimensions = optional(list(object({
        name     = string
        values   = list(string)
        operator = optional(string, "In")
      })), [])
      tags = optional(list(object({
        name     = string
        values   = list(string)
        operator = optional(string, "In")
      })), [])
    }))
  }))
  default = {}

  validation {
    condition     = alltrue([for b in values(var.subscription_budgets) : b.amount > 0])
    error_message = "Each subscription budget amount must be greater than 0."
  }

  validation {
    condition     = alltrue([for b in values(var.subscription_budgets) : contains(["BillingMonth", "BillingQuarter", "BillingAnnual", "Monthly", "Quarterly", "Annually"], b.time_grain)])
    error_message = "Each subscription budget time_grain must be one of BillingMonth, BillingQuarter, BillingAnnual, Monthly, Quarterly, or Annually."
  }

  validation {
    condition     = alltrue([for b in values(var.subscription_budgets) : length(b.notifications) > 0])
    error_message = "Each subscription budget needs at least one notification."
  }

  validation {
    condition = alltrue([for b in values(var.subscription_budgets) : alltrue([
      for n in values(b.notifications) : contains(["EqualTo", "GreaterThan", "GreaterThanOrEqualTo"], n.operator)
    ])])
    error_message = "Each notification operator must be EqualTo, GreaterThan, or GreaterThanOrEqualTo."
  }

  validation {
    condition = alltrue([for b in values(var.subscription_budgets) : alltrue([
      for n in values(b.notifications) : contains(["Actual", "Forecasted"], n.threshold_type)
    ])])
    error_message = "Each notification threshold_type must be Actual or Forecasted."
  }

  validation {
    condition = alltrue([for b in values(var.subscription_budgets) : alltrue([
      for n in values(b.notifications) : length(n.contact_emails) + length(n.contact_groups) + length(n.contact_roles) > 0
    ])])
    error_message = "Each notification needs at least one of contact_emails, contact_groups, or contact_roles."
  }
}

variable "subscription_exports" {
  description = "Subscription-scoped cost exports, keyed by export name. Writes a recurring CSV of the subscription's cost data to a storage container (storage_container_id is the container resource id). recurrence_period_start_date must be in the future when created."
  type = map(object({
    subscription_id              = string
    storage_container_id         = string
    root_folder_path             = optional(string, "cost-exports")
    recurrence_type              = optional(string, "Monthly")
    recurrence_period_start_date = string
    recurrence_period_end_date   = string
    active                       = optional(bool, true)
    file_format                  = optional(string, "Csv")
    export_type                  = optional(string, "Usage")
    time_frame                   = optional(string, "MonthToDate")
  }))
  default = {}

  validation {
    condition     = alltrue([for e in values(var.subscription_exports) : can(regex("^/subscriptions/[0-9a-fA-F-]{36}$", e.subscription_id))])
    error_message = "Each subscription_id must be the full subscription resource id (/subscriptions/<guid>)."
  }

  validation {
    condition     = alltrue([for e in values(var.subscription_exports) : contains(["Daily", "Weekly", "Monthly", "Annually"], e.recurrence_type)])
    error_message = "Each export recurrence_type must be one of Daily, Weekly, Monthly, or Annually."
  }

  validation {
    condition     = alltrue([for e in values(var.subscription_exports) : e.file_format == "Csv"])
    error_message = "Csv is the only file_format Azure supports for cost exports."
  }

  validation {
    condition     = alltrue([for e in values(var.subscription_exports) : contains(["Usage", "ActualCost", "AmortizedCost"], e.export_type)])
    error_message = "Each export_type must be one of Usage, ActualCost, or AmortizedCost."
  }

  validation {
    condition     = alltrue([for e in values(var.subscription_exports) : contains(["Custom", "BillingMonthToDate", "TheLastBillingMonth", "TheLastMonth", "WeekToDate", "MonthToDate"], e.time_frame)])
    error_message = "Each time_frame must be one of Custom, BillingMonthToDate, TheLastBillingMonth, TheLastMonth, WeekToDate, or MonthToDate."
  }

  validation {
    condition     = alltrue([for e in values(var.subscription_exports) : can(regex("/blobServices/default/containers/", e.storage_container_id))])
    error_message = "Each storage_container_id must be a container resource id (<storage account id>/blobServices/default/containers/<name>)."
  }
}

variable "subscription_views" {
  description = "Subscription-scoped saved cost views, keyed by view name (letters and numbers only). Aggregations are keyed by aggregation name (for example totalCost). Feed a view's key to a scheduled action to email it on a cadence."
  type = map(object({
    subscription_id = string
    display_name    = string
    chart_type      = optional(string, "StackedColumn")
    accumulated     = optional(bool, false)
    report_type     = optional(string, "Usage")
    timeframe       = optional(string, "MonthToDate")
    dataset = optional(object({
      granularity = optional(string, "Monthly")
      aggregations = optional(map(object({
        column_name = string
      })), { totalCost = { column_name = "Cost" } })
      groupings = optional(list(object({
        type = string
        name = string
      })), [])
      sortings = optional(list(object({
        direction = string
        name      = string
      })), [])
    }), {})
    kpis = optional(list(object({
      type = string
    })), [])
    pivots = optional(list(object({
      type = string
      name = string
    })), [])
  }))
  default = {}

  validation {
    condition     = alltrue([for v in values(var.subscription_views) : can(regex("^/subscriptions/[0-9a-fA-F-]{36}$", v.subscription_id))])
    error_message = "Each subscription_id must be the full subscription resource id (/subscriptions/<guid>)."
  }

  validation {
    condition     = alltrue([for v in values(var.subscription_views) : contains(["Area", "GroupedColumn", "Line", "StackedColumn", "Table"], v.chart_type)])
    error_message = "Each view chart_type must be one of Area, GroupedColumn, Line, StackedColumn, or Table."
  }

  validation {
    condition     = alltrue([for v in values(var.subscription_views) : v.report_type == "Usage"])
    error_message = "Usage is the only report_type Azure supports for cost views."
  }

  validation {
    condition     = alltrue([for v in values(var.subscription_views) : contains(["Custom", "MonthToDate", "WeekToDate", "YearToDate"], v.timeframe)])
    error_message = "Each view timeframe must be one of Custom, MonthToDate, WeekToDate, or YearToDate."
  }

  validation {
    condition     = alltrue([for v in values(var.subscription_views) : contains(["Daily", "Monthly"], v.dataset.granularity)])
    error_message = "Each view dataset granularity must be Daily or Monthly."
  }

  validation {
    condition     = alltrue([for v in values(var.subscription_views) : alltrue([for g in v.dataset.groupings : contains(["Dimension", "TagKey"], g.type)]) && alltrue([for p in v.pivots : contains(["Dimension", "TagKey"], p.type)])])
    error_message = "Grouping and pivot types must be Dimension or TagKey."
  }

  validation {
    condition     = alltrue([for v in values(var.subscription_views) : alltrue([for s in v.dataset.sortings : contains(["Ascending", "Descending"], s.direction)])])
    error_message = "Sorting directions must be Ascending or Descending."
  }

  validation {
    condition     = alltrue([for v in values(var.subscription_views) : alltrue([for k in v.kpis : contains(["Budget", "Forecast"], k.type)])])
    error_message = "KPI types must be Budget or Forecast."
  }

  validation {
    condition     = alltrue([for v in values(var.subscription_views) : v.chart_type == "Table" ? length(v.pivots) <= 3 : contains([0, 3], length(v.pivots))])
    error_message = "Azure requires exactly three pivots on a non-Table view: leave pivots empty to get the module's default three (ServiceName, ResourceGroupName, ResourceLocation) or supply exactly three. Table views take up to three."
  }
}
