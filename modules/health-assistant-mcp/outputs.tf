output "mcp_server_url" {
  value = var.resource_url
}

output "oauth_protected_resource_url" {
  value = "${trimsuffix(var.resource_url, "/api/mcp")}/.well-known/oauth-protected-resource/api/mcp"
}

output "mcp_resource_application_client_id" {
  value = azuread_application.mcp.client_id
}

output "mcp_scope" {
  value = local.mcp_scope_uri
}

output "settings" {
  description = "Native Health MCP resource. No client secrets."
  value = {
    HEALTH_MCP_TENANT_ID = var.tenant_id
    HEALTH_MCP_AUDIENCE  = azuread_application.mcp.client_id
    HEALTH_MCP_SCOPE     = local.mcp_scope_uri
    HEALTH_MCP_USERS     = join(",", var.allowed_user_object_ids)
    HEALTH_MCP_CLIENTS   = join(",", var.allowed_client_application_ids)
  }
  precondition {
    condition = length(var.allowed_user_object_ids) == 1 && length(var.allowed_client_application_ids) > 0 && alltrue([
      for id in concat(var.allowed_user_object_ids, var.allowed_client_application_ids) : can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", id))
    ])
    error_message = "Bind exactly one approved Entra user to the default athlete and specify at least one approved client."
  }
}
