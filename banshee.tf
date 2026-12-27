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

variable "banshee_scope_phase" {
  description = "Existing installations use prepare, cutover, disable, then manifest. Fresh installs use manifest."
  type        = string
  default     = "manifest"
}

module "banshee" {
  count  = var.banshee_access == null ? 0 : 1
  source = "./modules/banshee"

  scope_phase  = var.banshee_scope_phase
  access       = var.banshee_access
  suffix       = "${var.environment}-${random_string.module_suffix.result}"
  tenant_id    = var.tenant_id
  resource_url = local.banshee_resource
}

locals {
  # Derive this before the worker is configured to avoid a cycle with its Entra settings.
  vault_suffix     = "therobvault-${var.environment}-${random_string.module_suffix.result}"
  banshee_origin   = "https://lfa-${local.vault_suffix}.azurewebsites.net"
  banshee_resource = "${local.banshee_origin}/api/banshee/mcp"
}

output "banshee" {
  precondition {
    condition     = var.banshee_access == null || local.banshee_origin == "https://${module.the_rob_vault.function_app_fqdn}"
    error_message = "The registered Banshee resource must use the actual Vault hostname."
  }
  description = "OAuth connection for Banshee. Register the client and grant delegated consent separately."
  value = var.banshee_access == null ? null : {
    url       = local.banshee_resource
    metadata  = "${local.banshee_origin}/.well-known/oauth-protected-resource/api/banshee/mcp"
    audience  = module.banshee[0].settings.BANSHEE_AUDIENCE
    scope     = module.banshee[0].settings.BANSHEE_SCOPE
    authority = "https://login.microsoftonline.com/${var.tenant_id}/v2.0"
  }
}
