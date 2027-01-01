variable "banshee_settings" {
  description = "Null keeps the Banshee MCP endpoint disabled."
  type = object({
    BANSHEE_TENANT_ID = string
    BANSHEE_AUDIENCE  = string
    BANSHEE_SCOPE     = string
    BANSHEE_USERS     = string
    BANSHEE_CLIENTS   = string
  })
  default = null
}

resource "azurerm_storage_table" "banshee_limits" {
  count              = var.banshee_settings == null ? 0 : 1
  name               = "BansheeLimits"
  storage_account_id = azurerm_storage_account.the_rob_vault_storage.id
}

locals {
  banshee_settings = var.banshee_settings == null ? {} : merge(var.banshee_settings, {
    BANSHEE_LIMIT_TABLE = azurerm_storage_table.banshee_limits[0].name
    }, var.rahool_owner == null ? {} : {
    RAHOOL_OWNER_OID     = var.rahool_owner.oid
    RAHOOL_MEMBERSHIP_ID = var.rahool_owner.membership_id
  })
}

variable "rahool_owner" {
  description = "Bind the authorized Entra object ID to its Destiny membership. Null disables Rahool."
  type        = object({ oid = string, membership_id = string })
  default     = null
}
