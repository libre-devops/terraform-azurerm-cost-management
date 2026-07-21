variable "billing_account_id" {
  description = "Optional billing account id to demonstrate a billing-account-scoped export. Null by default: creating it needs Enterprise Agreement or Microsoft Customer Agreement billing permissions the CI principal does not have; the mocked tests cover it."
  type        = string
  default     = null
}

# Forwarded into the tags module for the DeployedBranch / DeployedRepo tags. The terraform-azure
# action fills these in CI via TF_VAR_deployed_branch / TF_VAR_deployed_repo; empty when run locally.
variable "deployed_branch" {
  description = "Git branch the deployment came from. Auto-filled in CI from TF_VAR_deployed_branch."
  type        = string
  default     = ""
}

variable "deployed_repo" {
  description = "Repository URL the deployment came from. Auto-filled in CI from TF_VAR_deployed_repo."
  type        = string
  default     = ""
}

variable "loc" {
  description = "Outfix: short Azure region code used in resource names (for example uks)."
  type        = string
  default     = "uks"
}

variable "management_group_id" {
  description = "Optional management group resource id to demonstrate a management-group-scoped budget. Null by default: the CI principal is scoped to a subscription, not a management group; the mocked tests cover it."
  type        = string
  default     = null
}

variable "regions" {
  description = "Map of short region codes to Azure region slugs."
  type        = map(string)
  default = {
    uks = "uksouth"
    ukw = "ukwest"
    eus = "eastus"
    euw = "westeurope"
  }
}

variable "short" {
  description = "Infix: short product code used in resource names."
  type        = string
  default     = "ldo"
}
