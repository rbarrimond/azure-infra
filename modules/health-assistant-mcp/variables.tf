variable "suffix" {
  description = "Unique suffix for MCP gateway resources."
  type        = string
}

variable "location" {
  description = "Azure region for API Management."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for the MCP gateway."
  type        = string
}

variable "tenant_id" {
  description = "Microsoft Entra tenant ID."
  type        = string
}

variable "key_vault_id" {
  description = "Key Vault containing backend credentials."
  type        = string
}

variable "function_app_name" {
  description = "Health Assistant Function App name."
  type        = string
}

variable "function_app_url" {
  description = "Health Assistant Function App backend URL."
  type        = string
}

variable "openapi_spec_url" {
  description = "URL of the authoritative Health Assistant OpenAPI document."
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics workspace used for APIM diagnostics."
  type        = string
}

variable "publisher_name" {
  description = "API Management publisher name."
  type        = string
}

variable "publisher_email" {
  description = "API Management publisher email."
  type        = string
}

variable "sku_name" {
  description = "Production API Management SKU."
  type        = string
  default     = "StandardV2_1"
}

variable "allowed_client_application_ids" {
  description = "Optional MCP client application IDs allowed to request the delegated scope."
  type        = list(string)
  default     = []
}

variable "allowed_user_object_ids" {
  description = "Optional Entra user object IDs allowed to invoke the MCP and source APIs."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for id in var.allowed_user_object_ids : can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", id))])
    error_message = "Each allowed user object ID must be a UUID."
  }
}

variable "mcp_tools" {
  description = "MCP tool names and descriptions mapped to Health Assistant OpenAPI operation IDs."
  type = map(object({
    operation_id = string
    description  = string
  }))
}

variable "default_tags" {
  description = "Tags applied to MCP gateway resources."
  type        = map(string)
  default     = {}
}
