provider "azurerm" {
  features {}

  # Optionally specify a subscription or tenant if needed
  subscription_id = var.subscription_id
  tenant_id       = var.tenant_id
}

provider "azuread" {
  tenant_id = var.tenant_id
}

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
    }
  }

  required_version = ">= 1.3.0"
}

resource "random_string" "module_suffix" {
  length  = 4
  upper   = false
  special = false
}

locals {
  health_assistant_suffix                         = "healthassistant-${var.environment}-${random_string.module_suffix.result}"
  health_assistant_function_app_name              = "func-${local.health_assistant_suffix}"
  onedrive_redirect_uri_effective                 = var.onedrive_redirect_uri != "" ? var.onedrive_redirect_uri : "https://${local.health_assistant_function_app_name}.azurewebsites.net/api/onedrive/callback"
  onedrive_redirect_uris_effective                = length(var.onedrive_redirect_uris) > 0 ? var.onedrive_redirect_uris : [local.onedrive_redirect_uri_effective]
  onedrive_app_display_name_effective             = var.onedrive_app_display_name != "" ? var.onedrive_app_display_name : "health-assistant-onedrive-${var.environment}"
  github_actions_repo_slug                        = replace(var.github_actions_repo, "/", "-")
  github_actions_app_name                         = "gha-${local.github_actions_repo_slug}-${var.environment}-${random_string.module_suffix.result}"
  github_actions_federated_credential_name        = "gha-${local.github_actions_repo_slug}-${var.environment}-${var.github_actions_branch}-deploy"
  github_actions_federated_credential_description = "GitHub Actions OIDC for ${var.github_actions_repo} - ${var.environment}, branch=${var.github_actions_branch}, deploy static site."
}

resource "azuread_application" "github_actions" {
  display_name = local.github_actions_app_name
}

resource "azuread_service_principal" "github_actions" {
  client_id = azuread_application.github_actions.client_id
}

resource "azuread_application_federated_identity_credential" "github_actions_main" {
  application_id = azuread_application.github_actions.id
  display_name   = local.github_actions_federated_credential_name
  description    = local.github_actions_federated_credential_description
  audiences      = ["api://AzureADTokenExchange"]
  issuer         = "https://token.actions.githubusercontent.com"
  subject        = "repo:${var.github_actions_repo}:ref:refs/heads/${var.github_actions_branch}"
}

resource "azuread_application" "onedrive" {
  count            = var.create_onedrive_app_registration ? 1 : 0
  display_name     = local.onedrive_app_display_name_effective
  sign_in_audience = "AzureADandPersonalMicrosoftAccount"

  api {
    requested_access_token_version = 2
  }

  web {
    redirect_uris = local.onedrive_redirect_uris_effective
  }
}

resource "azuread_application_password" "onedrive" {
  count          = var.create_onedrive_app_registration ? 1 : 0
  application_id = azuread_application.onedrive[0].id
}

locals {
  onedrive_client_id_effective     = var.create_onedrive_app_registration ? azuread_application.onedrive[0].client_id : var.onedrive_client_id
  onedrive_client_secret_effective = var.create_onedrive_app_registration ? azuread_application_password.onedrive[0].value : var.onedrive_client_secret
}

module "core" {
  source                                 = "./modules/core"
  suffix                                 = "core-${var.environment}-${random_string.module_suffix.result}"
  tenant_id                              = var.tenant_id
  region                                 = var.region
  key_vault_admin_object_id              = var.key_vault_admin_object_id
  postgres_version                       = var.postgres_version
  postgres_sku_name                      = var.postgres_sku_name
  postgres_storage_mb                    = var.postgres_storage_mb
  postgres_backup_retention_days         = var.postgres_backup_retention_days
  postgres_public_network_access_enabled = var.postgres_public_network_access_enabled
  postgres_allow_azure_services          = var.postgres_allow_azure_services
  default_tags = {
    environment = var.environment
    project     = "core"
  }
}

resource "azurerm_role_assignment" "github_actions_storage_blob_contributor" {
  scope                = module.core.storage_account_id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azuread_service_principal.github_actions.object_id
}

module "baldwin" {
  source                                 = "./modules/baldwin"
  suffix                                 = "baldwin-${var.environment}-${random_string.module_suffix.result}"
  location                               = var.region
  resource_group_name                    = module.core.resource_group_name
  zone_name                              = module.core.dns_zone_name
  service_plan_id                        = module.core.app_service_plan_id
  application_insights_key               = module.core.application_insights_key # Ensure the core module outputs this value
  application_insights_connection_string = module.core.application_insights_connection_string
  repository_url                         = "https://github.com/rbarrimond/baldwin-static.git"
  repository_token                       = var.github_token
  cognitive_account_name                 = module.core.cognitive_account_name
  cognitive_embedding_model_name         = var.cognitive_embedding_model_name
  cognitive_embedding_model_version      = var.cognitive_embedding_model_version
  default_tags = {
    environment = var.environment
    project     = "baldwin"
  }
}

module "the_rob_vault" {
  banshee_settings                       = one(module.banshee[*].settings)
  rahool_owner                           = var.rahool_owner
  source                                 = "./modules/the_rob_vault"
  suffix                                 = local.vault_suffix
  location                               = var.region
  tenant_id                              = var.tenant_id
  resource_group_name                    = module.core.resource_group_name
  zone_name                              = module.core.dns_zone_name
  service_plan_id                        = module.core.app_service_plan_id
  application_insights_key               = module.core.application_insights_key
  application_insights_connection_string = module.core.application_insights_connection_string
  key_vault_id                           = module.core.key_vault_id
  sql_server_name                        = module.core.sql_server_name
  bungie_client_id                       = var.bungie_client_id
  bungie_client_secret                   = var.bungie_client_secret
  bungie_redirect_uri                    = var.bungie_redirect_uri
  bungie_api_key                         = var.bungie_api_key
  log_analytics_workspace_id             = module.core.application_insights_workspace_id
  cognitive_account_name                 = module.core.cognitive_account_name
  kv_sql_admin_login_versionless_id      = module.core.kv_sql_admin_login_versionless_id
  kv_sql_admin_password_versionless_id   = module.core.kv_sql_admin_password_versionless_id

  default_tags = {
    environment = var.environment
    project     = "therobvault"
  }
}

module "health_assistant" {
  mcp_settings                                  = module.health_assistant_mcp.settings
  source                                        = "./modules/health-assistant"
  suffix                                        = local.health_assistant_suffix
  location                                      = var.region
  resource_group_name                           = module.core.resource_group_name
  zone_name                                     = module.core.dns_zone_name
  service_plan_id                               = module.core.app_service_plan_id
  application_insights_key                      = module.core.application_insights_key
  application_insights_connection_string        = module.core.application_insights_connection_string
  log_analytics_workspace_id                    = module.core.application_insights_workspace_id
  key_vault_id                                  = module.core.key_vault_id
  key_vault_url                                 = "https://${module.core.key_vault_name}.vault.azure.net/"
  tenant_id                                     = var.tenant_id
  withings_client_id                            = var.withings_client_id != null ? var.withings_client_id : ""
  withings_client_secret                        = var.withings_client_secret != null ? var.withings_client_secret : ""
  withings_refresh_token                        = var.withings_refresh_token != null ? var.withings_refresh_token : ""
  default_max_hr                                = var.default_max_hr
  default_ftp                                   = var.default_ftp
  hr_zone_basis                                 = var.hr_zone_basis
  hr_zone_reference_bpm                         = var.hr_zone_reference_bpm
  onedrive_client_id                            = local.onedrive_client_id_effective
  onedrive_client_secret                        = local.onedrive_client_secret_effective
  onedrive_redirect_uri                         = local.onedrive_redirect_uri_effective
  onedrive_scopes                               = var.onedrive_scopes
  onedrive_sync_lookback_days                   = var.onedrive_sync_lookback_days
  onedrive_folder_path                          = var.onedrive_folder_path
  onedrive_async_queue_enabled                  = var.onedrive_async_queue_enabled
  garmin_email                                  = var.garmin_email
  garmin_password                               = var.garmin_password
  garmin_sync_lookback_days                     = var.garmin_sync_lookback_days
  garmin_async_queue_enabled                    = var.garmin_async_queue_enabled
  planning_presync_garmin_activities_enabled    = var.planning_presync_garmin_activities_enabled
  planning_presync_garmin_physiometrics_enabled = var.planning_presync_garmin_physiometrics_enabled
  intervals_api_key                             = var.intervals_api_key
  intervals_sync_lookback_days                  = var.intervals_sync_lookback_days
  intervals_athlete_id                          = var.intervals_athlete_id
  plugin_logo_url                               = var.health_assistant_plugin_logo_url
  plugin_contact_email                          = var.health_assistant_plugin_contact_email
  plugin_legal_url                              = var.health_assistant_plugin_legal_url
  default_tags = {
    environment = var.environment
    project     = "health-assistant"
  }

  depends_on = [module.core, module.the_rob_vault]
}

module "health_assistant_mcp" {
  source                         = "./modules/health-assistant-mcp"
  suffix                         = local.health_assistant_suffix
  tenant_id                      = var.tenant_id
  resource_url                   = "https://${local.health_assistant_function_app_name}.azurewebsites.net/api/mcp"
  allowed_client_application_ids = var.health_assistant_mcp_allowed_client_application_ids
  allowed_user_object_ids        = var.health_assistant_mcp_allowed_user_object_ids
}
