# No state backend, tenant access or real credentials required.
mock_provider "azurerm" {}
mock_provider "azuread" {
  mock_resource "azuread_application" {
    override_during = plan
    defaults = {
      client_id = "11111111-1111-1111-1111-111111111111"
    }
  }
}
mock_provider "azapi" {}
mock_provider "random" {}

variables {
  access = {
    user_object_ids        = ["22222222-2222-2222-2222-222222222222"]
    client_application_ids = ["33333333-3333-3333-3333-333333333333"]
  }
  suffix              = "test"
  tenant_id           = "44444444-4444-4444-4444-444444444444"
  resource_group_name = "test-rg"
  key_vault_id        = "/subscriptions/55555555-5555-5555-5555-555555555555/resourceGroups/test-rg/providers/Microsoft.KeyVault/vaults/test-vault"
  gateway_secret_id   = "https://test-vault.vault.azure.net/secrets/banshee-gateway-secret"
  function_name       = "example-function"
  function_host       = "example-function.azurewebsites.net"
  apim_id             = "/subscriptions/55555555-5555-5555-5555-555555555555/resourceGroups/test-rg/providers/Microsoft.ApiManagement/service/test-apim"
  apim_name           = "test-apim"
  gateway_url         = "https://test-apim.azure-api.net"
  metadata_api        = "oauth-protected-resource"
}

run "read_only_gateway" {
  command = plan

  assert {
    condition = length(azapi_resource.tool) == 2 && length(azurerm_api_management_api_operation.read) == 2 && alltrue([
      for op in azurerm_api_management_api_operation.read :
      op.method == "GET" && contains(["/weapons", "/weapons/{weaponHash}/sockets"], op.url_template)
    ])
    error_message = "Expose exactly the two catalog operations."
  }
  assert {
    condition     = azurerm_api_management_api.source.service_url == "https://example-function.azurewebsites.net/api/banshee" && output.connection.metadata == "https://test-apim.azure-api.net/.well-known/oauth-protected-resource/banshee-mcp/mcp"
    error_message = "Use the Banshee backend and path-specific OAuth discovery."
  }
  assert {
    condition = alltrue([for policy in [azurerm_api_management_api_policy.source.xml_content, azurerm_api_management_api_policy.server.xml_content] :
      alltrue([for required in ["validate-jwt", "weapons.read", "11111111-1111-1111-1111-111111111111", "22222222-2222-2222-2222-222222222222", "33333333-3333-3333-3333-333333333333"] : strcontains(policy, required)])
    ])
    error_message = "Both public paths must enforce token audience, scope, user and client."
  }
  assert {
    condition     = alltrue([for required in ["{{banshee-function-key}}", "{{banshee-gateway-secret}}", "name=\"code\" exists-action=\"delete\"", "name=\"Authorization\" exists-action=\"delete\""] : strcontains(azurerm_api_management_api_policy.source.xml_content, required)])
    error_message = "Protect the backend and strip client credentials."
  }
}
