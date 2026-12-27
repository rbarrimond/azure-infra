# ============================================================================
# Module: the_rob_vault
# Purpose: Provisions Destiny 2 Vault Sentinel backend resources in Azure
# Resources:
#   - Azure SQL Database (serverless, protected by Key Vault)
#   - Azure Storage Account
#   - Azure Key Vault secrets for Bungie API and storage credentials
#   - Azure Linux Function App (Python)
#   - DNS, TLS, and monitoring integrations
#   - Azure Cognitive Services deployment for OpenAI (GPT-4.1-nano)
# Key Configuration:
#   - Managed Identity for secure access
#   - Key Vault integration for secrets
#   - Diagnostic settings for monitoring
#   - Custom DNS and SSL certificate binding
#   - Cognitive deployment for LLM-powered SQL translation
# ============================================================================

# =====================
# SQL Database & Password
# =====================
data "azurerm_mssql_server" "core_sql_server" {
  name                = var.sql_server_name
  resource_group_name = var.resource_group_name
}

resource "azurerm_mssql_database" "the_rob_vault_db" {
  name                        = "db-${var.suffix}"
  server_id                   = data.azurerm_mssql_server.core_sql_server.id
  sku_name                    = "GP_S_Gen5_1" # General Purpose, Serverless, Gen5, 1 vCore
  min_capacity                = 0.5           # Serverless minimum vCores
  auto_pause_delay_in_minutes = 60            # Auto-pause after 60 minutes inactivity
  zone_redundant              = false
  tags                        = var.default_tags

  lifecycle {
    prevent_destroy = true
  }
}

# Generate a random password for the agent user
resource "random_password" "robvaultagent" {
  length  = 32
  special = true
}

# Store the agent user password in Key Vault
resource "azurerm_key_vault_secret" "robvaultagent_password" {
  name         = "robVaultAgentPassword"
  value        = random_password.robvaultagent.result
  key_vault_id = var.key_vault_id
}

# =====================
# Storage Account
# =====================

resource "azurerm_storage_account" "the_rob_vault_storage" {
  name                     = "sa${substr(replace(lower(var.suffix), "-", ""), 0, 19)}"
  resource_group_name      = var.resource_group_name
  location                 = var.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  tags                     = var.default_tags
}

# =====================
# Key Vault Secrets
# =====================

resource "azurerm_key_vault_secret" "bungieClientId" {
  name         = "bungieClientId"
  value        = var.bungie_client_id
  key_vault_id = var.key_vault_id
}

resource "azurerm_key_vault_secret" "bungieClientSecret" {
  name         = "bungieClientSecret"
  value        = var.bungie_client_secret
  key_vault_id = var.key_vault_id
}

resource "azurerm_key_vault_secret" "bungieRedirectUri" {
  name         = "bungieRedirectUri"
  value        = var.bungie_redirect_uri
  key_vault_id = var.key_vault_id
}

resource "azurerm_key_vault_secret" "bungieApiKey" {
  name         = "bungieApiKey"
  value        = var.bungie_api_key
  key_vault_id = var.key_vault_id
}

resource "azurerm_key_vault_secret" "storageConnectionString" {
  name         = "storageConnectionString"
  value        = azurerm_storage_account.the_rob_vault_storage.primary_connection_string
  key_vault_id = var.key_vault_id
}

# =====================
# Function App
# =====================

resource "azurerm_linux_function_app" "the_rob_vault" {
  name                        = "lfa-${var.suffix}"
  location                    = var.location
  resource_group_name         = var.resource_group_name
  service_plan_id             = var.service_plan_id
  storage_account_name        = azurerm_storage_account.the_rob_vault_storage.name
  storage_account_access_key  = azurerm_storage_account.the_rob_vault_storage.primary_access_key
  builtin_logging_enabled     = false
  functions_extension_version = var.function_extension_version
  https_only                  = true
  tags                        = var.default_tags

  site_config {
    always_on                              = true
    application_insights_connection_string = var.application_insights_connection_string
    health_check_path                      = "/api/health"
    health_check_eviction_time_in_min      = "10"

    application_stack {
      python_version = var.python_version
    }
  }

  app_settings = merge({
    "BUNGIE_CLIENT_ID"                = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.bungieClientId.versionless_id})"
    "BUNGIE_CLIENT_SECRET"            = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.bungieClientSecret.versionless_id})"
    "BUNGIE_REDIRECT_URI"             = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.bungieRedirectUri.versionless_id})"
    "BUNGIE_API_KEY"                  = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.bungieApiKey.versionless_id})"
    "AZURE_STORAGE_CONNECTION_STRING" = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.storageConnectionString.versionless_id})"
    "AZURE_SQL_SERVER"                = data.azurerm_mssql_server.core_sql_server.name
    "AZURE_SQL_DATABASE"              = azurerm_mssql_database.the_rob_vault_db.name
    "AZURE_SQL_ADMIN_LOGIN"           = "@Microsoft.KeyVault(SecretUri=${var.kv_sql_admin_login_versionless_id})"
    "AZURE_SQL_ADMIN_PASSWORD"        = "@Microsoft.KeyVault(SecretUri=${var.kv_sql_admin_password_versionless_id})"
    "AZURE_OPENAI_ENDPOINT"           = data.azurerm_cognitive_account.the_rob_vault_cognitive.endpoint
    "AZURE_OPENAI_API_KEY"            = data.azurerm_cognitive_account.the_rob_vault_cognitive.primary_access_key
    "AZURE_OPENAI_DEPLOYMENT"         = azurerm_cognitive_deployment.the_rob_vault_cognitive.model[0].name
    "AZURE_OPENAI_API_VERSION"        = azurerm_cognitive_deployment.the_rob_vault_cognitive.model[0].version
    "SCM_DO_BUILD_DURING_DEPLOYMENT"  = "0"
    "ENABLE_ORYX_BUILD"               = "false"
    "WEBSITE_RUN_FROM_PACKAGE"        = "1"
  }, local.banshee_settings)

  identity {
    type = "SystemAssigned"
  }

  lifecycle {
    ignore_changes = [
      app_settings["BUILD_FLAGS"],
      app_settings["XDG_CACHE_HOME"],
      tags["hidden-link: /app-insights-resource-id"]
    ]
  }
}

# =====================
# DNS & TLS
# =====================

resource "azurerm_dns_cname_record" "the_rob_vault" {
  name                = "therobvault"
  zone_name           = var.zone_name
  resource_group_name = var.resource_group_name
  ttl                 = 300
  record              = azurerm_linux_function_app.the_rob_vault.default_hostname
}

resource "azurerm_app_service_custom_hostname_binding" "the_rob_vault" {
  hostname            = "therobvault.${var.zone_name}"
  app_service_name    = azurerm_linux_function_app.the_rob_vault.name
  resource_group_name = var.resource_group_name
}

resource "azurerm_app_service_managed_certificate" "the_rob_vault_cert" {
  custom_hostname_binding_id = azurerm_app_service_custom_hostname_binding.the_rob_vault.id
}

resource "azurerm_app_service_certificate_binding" "the_rob_vault_tls" {
  hostname_binding_id = azurerm_app_service_custom_hostname_binding.the_rob_vault.id
  certificate_id      = azurerm_app_service_managed_certificate.the_rob_vault_cert.id
  ssl_state           = "SniEnabled"
}

# =====================
# Monitoring & Access Policies
# =====================

resource "azurerm_monitor_diagnostic_setting" "the_rob_vault_function" {
  name                       = "diag-${var.suffix}"
  target_resource_id         = azurerm_linux_function_app.the_rob_vault.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "FunctionAppLogs"
  }
  enabled_metric {
    category = "AllMetrics"
  }
}

resource "azurerm_key_vault_access_policy" "the_rob_vault_function" {
  key_vault_id = var.key_vault_id
  tenant_id    = var.tenant_id
  object_id    = azurerm_linux_function_app.the_rob_vault.identity[0].principal_id

  secret_permissions = [
    "Get",
    "List"
  ]
}

# =====================
# Cognitive Services
# =====================

data "azurerm_cognitive_account" "the_rob_vault_cognitive" {
  name                = var.cognitive_account_name
  resource_group_name = var.resource_group_name
}

resource "azurerm_cognitive_deployment" "the_rob_vault_cognitive" {
  name                 = "cog-${var.suffix}"
  cognitive_account_id = data.azurerm_cognitive_account.the_rob_vault_cognitive.id

  model {
    format  = "OpenAI"
    name    = var.cognitive_model_name
    version = var.cognitive_model_version
  }

  sku {
    name     = "GlobalStandard"
    capacity = 10
  }

}

