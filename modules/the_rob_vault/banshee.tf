variable "enable_banshee" {
  type    = bool
  default = false
}

resource "random_password" "banshee_gateway" {
  count   = var.enable_banshee ? 1 : 0
  length  = 48
  special = false
}

resource "azurerm_key_vault_secret" "banshee_gateway" {
  count        = var.enable_banshee ? 1 : 0
  name         = "banshee-gateway-secret"
  key_vault_id = var.key_vault_id
  value        = random_password.banshee_gateway[0].result
}

output "banshee_gateway_secret_id" {
  value = one(azurerm_key_vault_secret.banshee_gateway[*].versionless_id)
}

locals {
  banshee_settings = var.enable_banshee ? {
    BANSHEE_GATEWAY_SECRET = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.banshee_gateway[0].versionless_id})"
  } : {}
}
