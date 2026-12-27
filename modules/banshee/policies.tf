locals {
  metadata_json = jsonencode({
    resource                 = local.mcp_url
    authorization_servers    = ["https://login.microsoftonline.com/${var.tenant_id}/v2.0"]
    scopes_supported         = [local.scope_uri]
    bearer_methods_supported = ["header"]
  })

  # Require the same delegated token at either public entry point.
  authorization = <<-XML
    <validate-jwt header-name="Authorization" require-scheme="Bearer" failed-validation-httpcode="401" failed-validation-error-message="Banshee authorization required.">
      <openid-config url="https://login.microsoftonline.com/${var.tenant_id}/v2.0/.well-known/openid-configuration" />
      <audiences><audience>${azuread_application.banshee.client_id}</audience></audiences>
      <required-claims>
        <claim name="scp" match="any" separator=" "><value>${local.scope}</value></claim>
        <claim name="oid" match="any">
          ${join("", [for id in var.access.user_object_ids : "<value>${lower(id)}</value>"])}
        </claim>
        <claim name="azp" match="any">
          ${join("", [for id in var.access.client_application_ids : "<value>${lower(id)}</value>"])}
        </claim>
      </required-claims>
    </validate-jwt>
  XML
}

resource "azurerm_api_management_api_policy" "source" {
  api_name            = azurerm_api_management_api.source.name
  api_management_name = var.apim_name
  resource_group_name = var.resource_group_name
  xml_content         = <<-XML
    <policies>
      <inbound>
        <base />
        ${local.authorization}
        <rate-limit-by-key calls="60" renewal-period="60" counter-key="@(&quot;banshee-source-&quot; + context.Request.IpAddress)" />
        <set-query-parameter name="code" exists-action="delete" />
        <set-header name="Authorization" exists-action="delete" />
        <set-header name="x-functions-key" exists-action="override"><value>{{banshee-function-key}}</value></set-header>
        <set-header name="x-banshee-gateway" exists-action="override"><value>{{banshee-gateway-secret}}</value></set-header>
      </inbound>
      <backend><base /></backend>
      <outbound><base /></outbound>
      <on-error><base /></on-error>
    </policies>
  XML
  depends_on          = [azurerm_api_management_named_value.credential]
}

resource "azurerm_api_management_api_policy" "server" {
  api_name            = azapi_resource.server.name
  api_management_name = var.apim_name
  resource_group_name = var.resource_group_name
  xml_content         = <<-XML
    <policies>
      <inbound>
        <base />
        ${local.authorization}
        <rate-limit-by-key calls="60" renewal-period="60" counter-key="@(&quot;banshee-mcp-&quot; + context.Request.IpAddress)" />
      </inbound>
      <backend><base /></backend>
      <outbound><base /></outbound>
      <on-error>
        <choose>
          <when condition="@(context.LastError != null &amp;&amp; context.LastError.Source == &quot;validate-jwt&quot;)">
            <set-header name="WWW-Authenticate" exists-action="override">
              <value>Bearer resource_metadata="${local.metadata_url}", scope="${local.scope_uri}"</value>
            </set-header>
          </when>
        </choose>
        <base />
      </on-error>
    </policies>
  XML
}

# Share the existing .well-known API. Leave its root Health metadata intact.
resource "azurerm_api_management_api_operation" "metadata" {
  api_name            = var.metadata_api
  api_management_name = var.apim_name
  resource_group_name = var.resource_group_name
  operation_id        = "get-banshee-protected-resource"
  display_name        = "Banshee OAuth protected resource"
  method              = "GET"
  url_template        = "/oauth-protected-resource/${local.server_id}/mcp"
  response {
    status_code = 200
  }
}

resource "azurerm_api_management_api_operation_policy" "metadata" {
  operation_id        = azurerm_api_management_api_operation.metadata.operation_id
  api_name            = var.metadata_api
  api_management_name = var.apim_name
  resource_group_name = var.resource_group_name
  xml_content         = <<-XML
    <policies>
      <inbound>
        <base />
        <return-response>
          <set-status code="200" reason="OK" />
          <set-header name="Content-Type" exists-action="override"><value>application/json</value></set-header>
          <set-body>${local.metadata_json}</set-body>
        </return-response>
      </inbound>
      <backend><base /></backend>
      <outbound><base /></outbound>
      <on-error><base /></on-error>
    </policies>
  XML
}
