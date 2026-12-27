# Independent opt-in. Never inherit Health Assistant's users or client IDs.
variable "banshee_access" {
  description = "Enable Banshee only with explicitly approved Entra user and OAuth client IDs."
  type = object({
    user_object_ids        = set(string)
    client_application_ids = set(string)
  })
  default = null
  validation {
    condition = var.banshee_access == null ? true : try(
      length(var.banshee_access.user_object_ids) > 0 &&
      length(var.banshee_access.client_application_ids) > 0 &&
      alltrue([for id in setunion(var.banshee_access.user_object_ids, var.banshee_access.client_application_ids) :
        can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", id))
    ]), false)
    error_message = "Provide non-empty sets of user object IDs and client application IDs as UUIDs."
  }
}

module "banshee" {
  count  = var.banshee_access == null ? 0 : 1
  source = "./modules/banshee"

  access              = var.banshee_access
  suffix              = "${var.environment}-${random_string.module_suffix.result}"
  tenant_id           = var.tenant_id
  resource_group_name = module.core.resource_group_name
  key_vault_id        = module.core.key_vault_id
  function_name       = module.the_rob_vault.function_app_name
  function_host       = module.the_rob_vault.function_app_fqdn
  gateway_secret_id   = module.the_rob_vault.banshee_gateway_secret_id
  apim_id             = module.health_assistant_mcp.apim_id
  apim_name           = module.health_assistant_mcp.apim_name
  gateway_url         = module.health_assistant_mcp.gateway_url
  metadata_api        = module.health_assistant_mcp.metadata_api

  depends_on = [module.health_assistant_mcp]
}

output "banshee" {
  description = "Connection details for the read-only Banshee MCP server when enabled."
  value       = one(module.banshee[*].connection)
}
