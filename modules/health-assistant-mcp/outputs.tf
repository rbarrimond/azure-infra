output "apim_id" {
  value = azurerm_api_management.health_assistant_mcp.id
}

output "apim_name" {
  value = azurerm_api_management.health_assistant_mcp.name
}

output "mcp_server_url" {
  value = "${azurerm_api_management.health_assistant_mcp.gateway_url}/${local.mcp_server_id}/mcp"
}

output "oauth_protected_resource_url" {
  value = "${azurerm_api_management.health_assistant_mcp.gateway_url}/.well-known/oauth-protected-resource"
}

output "mcp_resource_application_client_id" {
  value = azuread_application.mcp.client_id
}

output "mcp_scope" {
  value = local.mcp_scope_uri
}

output "gateway_url" {
  value = azurerm_api_management.health_assistant_mcp.gateway_url
}

output "metadata_api" {
  value = azurerm_api_management_api.oauth_metadata.name
}
