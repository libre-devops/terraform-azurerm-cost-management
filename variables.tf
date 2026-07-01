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
