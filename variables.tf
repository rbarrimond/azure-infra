
variable "onedrive_folder_path" {
  description = "OneDrive folder path for health data."
  type        = string
  default     = "/Apps/HealthFit"
}

variable "subscription_id" {
  description = "The subscription ID for the Azure account"
  type        = string
}

variable "tenant_id" {
  description = "The tenant ID for the Azure account"
  type        = string
}

variable "region" {
  description = "The Azure region where resources will be deployed"
  type        = string
}

variable "environment" {
  description = "The environment for the deployment (e.g., dev, prod)"
  type        = string
  default     = "prod"
}

variable "github_token" {
  description = "GitHub token for accessing the repository"
  type        = string
  sensitive   = true
}

variable "bungie_client_id" {
  description = "Bungie API client ID"
  type        = string
  sensitive   = true
}

variable "bungie_client_secret" {
  description = "Bungie API client secret"
  type        = string
  sensitive   = true
}

variable "bungie_redirect_uri" {
  description = "Bungie API redirect URI"
  type        = string
  sensitive   = true
}

variable "bungie_api_key" {
  description = "Bungie API Key."
  type        = string
  sensitive   = true
}

variable "key_vault_admin_object_id" {
  description = "The object ID of the user or service principal to be granted Key Vault admin permissions."
  type        = string
}

variable "github_actions_repo" {
  description = "GitHub org/repo used by the OIDC federated credential."
  type        = string
  default     = "rbarrimond/azure-infra"
}

variable "github_actions_branch" {
  description = "GitHub branch used by the OIDC federated credential."
  type        = string
  default     = "static"
}

variable "withings_client_id" {
  description = "Withings API client ID"
  type        = string
  sensitive   = true
  default     = null
}

variable "withings_client_secret" {
  description = "Withings API client secret"
  type        = string
  sensitive   = true
  default     = null
}

variable "withings_refresh_token" {
  description = "Withings API refresh token"
  type        = string
  sensitive   = true
  default     = null
}






variable "default_max_hr" {
  description = "Default maximum heart rate (bpm) passed to health assistant module."
  type        = string
  default     = "190"
}

variable "default_ftp" {
  description = "Default Functional Threshold Power (watts) passed to health assistant module."
  type        = string
  default     = "250"
}

variable "hr_zone_basis" {
  description = "Basis for heart rate zone calculations passed to health assistant module."
  type        = string
  default     = "HRmax"
}

variable "hr_zone_reference_bpm" {
  description = "Reference BPM (e.g., LTHR) passed to health assistant module."
  type        = string
  default     = "0"
}

variable "health_assistant_plugin_logo_url" {
  description = "Logo URL for Health Assistant ChatGPT Actions plugin."
  type        = string
  default     = "https://via.placeholder.com/128.png?text=Health+Assistant"
}

variable "health_assistant_plugin_contact_email" {
  description = "Contact email for Health Assistant ChatGPT Actions plugin."
  type        = string
  default     = "rbarrimond+health-assistant@users.noreply.github.com"
}

variable "health_assistant_plugin_legal_url" {
  description = "Legal info URL for Health Assistant ChatGPT Actions plugin."
  type        = string
  default     = "https://github.com/rbarrimond/health_assistant/blob/main/README.md"
}

variable "health_assistant_mcp_openapi_spec_url" {
  description = "Authoritative OpenAPI URL imported by APIM for MCP tool generation."
  type        = string
  default     = "https://raw.githubusercontent.com/rbarrimond/health_assistant/main/api_docs/openapi.yaml"
}

variable "health_assistant_mcp_publisher_name" {
  description = "Publisher name displayed by API Management."
  type        = string
  default     = "Robert Barrimond"
}

variable "health_assistant_mcp_publisher_email" {
  description = "Publisher email used for API Management notifications."
  type        = string
  default     = "rbarrimond+health-assistant@users.noreply.github.com"
}

variable "health_assistant_mcp_allowed_client_application_ids" {
  description = "Optional Entra client application IDs allowed to call Health Assistant MCP. Set after registering the ChatGPT MCP OAuth client."
  type        = list(string)
  default     = []
}

variable "health_assistant_mcp_allowed_user_object_ids" {
  description = "Optional Entra user object IDs allowed to call Health Assistant MCP."
  type        = list(string)
  default     = []
}

variable "onedrive_client_id" {
  description = "OneDrive (personal) OAuth client ID."
  type        = string
  default     = ""
}

variable "onedrive_client_secret" {
  description = "OneDrive (personal) OAuth client secret."
  type        = string
  default     = ""
}

variable "onedrive_redirect_uri" {
  description = "OneDrive OAuth redirect URI."
  type        = string
  default     = ""
}

variable "onedrive_redirect_uris" {
  description = "Optional list of OneDrive OAuth redirect URIs for the app registration."
  type        = list(string)
  default     = []
}

variable "create_onedrive_app_registration" {
  description = "Whether to create the OneDrive app registration in Azure AD."
  type        = bool
  default     = false
}

variable "onedrive_app_display_name" {
  description = "Display name for the OneDrive Azure AD app registration."
  type        = string
  default     = ""
}

variable "onedrive_scopes" {
  description = "OneDrive OAuth scopes."
  type        = string
  default     = "Files.ReadWrite offline_access"
}

variable "onedrive_sync_lookback_days" {
  description = "Default lookback window (days) for OneDrive sync."
  type        = number
  default     = 30
}

variable "onedrive_async_queue_enabled" {
  description = "Whether to enable async queue mode for OneDrive ingestion ('true'/'false')."
  type        = string
  default     = "false"
}

variable "garmin_email" {
  description = "Garmin account email address."
  type        = string
  sensitive   = true
}

variable "garmin_password" {
  description = "Garmin account password."
  type        = string
  sensitive   = true
}

variable "garmin_sync_lookback_days" {
  description = "Default lookback window (days) for Garmin sync."
  type        = number
  default     = 30
}

variable "garmin_async_queue_enabled" {
  description = "Whether to enable async queue mode for Garmin ingestion ('true'/'false')."
  type        = string
  default     = "false"
}

variable "planning_presync_garmin_activities_enabled" {
  description = "Whether planning-context pre-sync executes Garmin activity sync."
  type        = string
  default     = "false"
}

variable "planning_presync_garmin_physiometrics_enabled" {
  description = "Whether planning-context pre-sync executes Garmin physiometrics sync."
  type        = string
  default     = "false"
}

variable "intervals_api_key" {
  description = "Intervals.icu API key (used as HTTP Basic password with username API_KEY)."
  type        = string
  sensitive   = true
}

variable "intervals_sync_lookback_days" {
  description = "Default lookback window (days) for Intervals sync."
  type        = number
  default     = 30
}

variable "intervals_athlete_id" {
  description = "Intervals.icu athlete ID"
  type        = string
  default     = ""
}

variable "cognitive_embedding_model_name" {
  description = "The Azure OpenAI embedding model to deploy in the Baldwin module (e.g. text-embedding-3-small)."
  type        = string
  default     = "text-embedding-3-small"
}

variable "cognitive_embedding_model_version" {
  description = "The version of the Azure OpenAI embedding model to deploy in the Baldwin module."
  type        = string
  default     = "1"
}

variable "postgres_version" {
  description = "PostgreSQL major version for Azure Database for PostgreSQL Flexible Server."
  type        = string
  default     = "16"
}

variable "postgres_sku_name" {
  description = "Compute SKU name for Azure Database for PostgreSQL Flexible Server."
  type        = string
  default     = "B_Standard_B1ms"
}

variable "postgres_storage_mb" {
  description = "Allocated storage in MB for PostgreSQL Flexible Server."
  type        = number
  default     = 32768
}

variable "postgres_backup_retention_days" {
  description = "Backup retention in days for PostgreSQL Flexible Server."
  type        = number
  default     = 7
}

variable "postgres_public_network_access_enabled" {
  description = "Enable public network access for PostgreSQL Flexible Server."
  type        = bool
  default     = true
}

variable "postgres_allow_azure_services" {
  description = "Allow connections from Azure services to PostgreSQL Flexible Server."
  type        = bool
  default     = true
}