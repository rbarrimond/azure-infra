terraform {
  required_providers {
    azuread = {
      source = "hashicorp/azuread"
    }
    azurerm = {
      source = "hashicorp/azurerm"
    }
    azapi = {
      source = "Azure/azapi"
    }
    external = {
      source = "hashicorp/external"
    }
    http = {
      source = "hashicorp/http"
    }
    random = {
      source = "hashicorp/random"
    }
  }
}

locals {
  apim_name              = "apim-health-mcp-${var.suffix}"
  source_api_name        = "health-assistant-source"
  mcp_server_id          = "health-assistant-mcp"
  mcp_scope              = "mcp.access"
  mcp_identifier_uri     = "api://health-assistant-mcp-${var.suffix}"
  mcp_scope_uri          = "${local.mcp_identifier_uri}/${local.mcp_scope}"
  mcp_audience           = azuread_application.mcp.client_id
  mcp_allowed_client_xml = length(var.allowed_client_application_ids) == 0 ? "" : <<-XML
    <claim name="azp" match="any">
      ${join("", [for client_id in var.allowed_client_application_ids : "<value>${client_id}</value>"])}
    </claim>
  XML
  mcp_allowed_user_xml   = length(var.allowed_user_object_ids) == 0 ? "" : <<-XML
    <claim name="oid" match="any">
      ${join("", [for object_id in var.allowed_user_object_ids : "<value>${lower(object_id)}</value>"])}
    </claim>
  XML
}

data "http" "health_assistant_openapi" {
  url = var.openapi_spec_url
}

data "external" "openapi_apim" {
  program = ["ruby", "${path.module}/convert_openapi.rb"]
  query = {
    content = data.http.health_assistant_openapi.response_body
  }
}

data "azurerm_function_app_host_keys" "health_assistant" {
  name                = var.function_app_name
  resource_group_name = var.resource_group_name
}

resource "random_uuid" "mcp_access_scope_id" {}

resource "azuread_application" "mcp" {
  display_name     = "health-assistant-mcp-${var.suffix}"
  sign_in_audience = "AzureADMyOrg"
  identifier_uris  = [local.mcp_identifier_uri]

  api {
    requested_access_token_version = 2

    oauth2_permission_scope {
      id                         = random_uuid.mcp_access_scope_id.result
      admin_consent_description  = "Call Health Assistant MCP tools through Azure API Management."
      admin_consent_display_name = "Access Health Assistant MCP"
      enabled                    = true
      type                       = "User"
      user_consent_description   = "Allow ChatGPT to call your Health Assistant MCP tools."
      user_consent_display_name  = "Access Health Assistant data"
      value                      = local.mcp_scope
    }
  }
}

resource "azuread_service_principal" "mcp" {
  client_id = azuread_application.mcp.client_id
  feature_tags {
    enterprise = true
  }
}

resource "azurerm_api_management" "health_assistant_mcp" {
  name                = local.apim_name
  location            = var.location
  resource_group_name = var.resource_group_name
  publisher_name      = var.publisher_name
  publisher_email     = var.publisher_email
  sku_name            = var.sku_name
  tags                = var.default_tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_key_vault_secret" "function_key" {
  name         = "health-assistant-apim-function-key"
  value        = data.azurerm_function_app_host_keys.health_assistant.default_function_key
  key_vault_id = var.key_vault_id

  depends_on = [data.azurerm_function_app_host_keys.health_assistant]
}

resource "azurerm_key_vault_access_policy" "apim_function_key" {
  key_vault_id = var.key_vault_id
  tenant_id    = var.tenant_id
  object_id    = azurerm_api_management.health_assistant_mcp.identity[0].principal_id

  secret_permissions = ["Get"]
}

resource "azurerm_api_management_named_value" "function_key" {
  name                = "health-assistant-function-key"
  resource_group_name = var.resource_group_name
  api_management_name = azurerm_api_management.health_assistant_mcp.name
  display_name        = "health-assistant-function-key"
  secret              = true

  value_from_key_vault {
    secret_id = azurerm_key_vault_secret.function_key.versionless_id
  }

  depends_on = [
    azurerm_key_vault_access_policy.apim_function_key,
    azurerm_key_vault_secret.function_key,
  ]
}

resource "azurerm_api_management_api" "health_assistant_source" {
  name                  = local.source_api_name
  resource_group_name   = var.resource_group_name
  api_management_name   = azurerm_api_management.health_assistant_mcp.name
  revision              = "1"
  display_name          = "Health Assistant MCP Source API"
  path                  = "health-assistant-source"
  protocols             = ["https"]
  service_url           = var.function_app_url
  subscription_required = false

  import {
    content_format = "openapi"
    content_value  = data.external.openapi_apim.result.content
  }
}

resource "azurerm_api_management_api_policy" "health_assistant_source" {
  api_name            = azurerm_api_management_api.health_assistant_source.name
  api_management_name = azurerm_api_management.health_assistant_mcp.name
  resource_group_name = var.resource_group_name
  xml_content         = <<-XML
    <policies>
      <inbound>
        <base />
        <validate-jwt header-name="Authorization" failed-validation-httpcode="401" failed-validation-error-message="Unauthorized. A valid Health Assistant MCP access token is required.">
          <openid-config url="https://login.microsoftonline.com/${var.tenant_id}/v2.0/.well-known/openid-configuration" />
          <audiences>
            <audience>${local.mcp_audience}</audience>
          </audiences>
          <required-claims>
            <claim name="scp" match="any">
              <value>${local.mcp_scope}</value>
            </claim>
            ${local.mcp_allowed_client_xml}
            ${local.mcp_allowed_user_xml}
          </required-claims>
        </validate-jwt>
        <set-header name="x-functions-key" exists-action="override">
          <value>{{health-assistant-function-key}}</value>
        </set-header>
        <set-header name="Authorization" exists-action="delete" />
        <set-query-parameter name="code" exists-action="delete" />
      </inbound>
      <backend>
        <base />
      </backend>
      <outbound>
        <base />
      </outbound>
      <on-error>
        <base />
      </on-error>
    </policies>
  XML

  depends_on = [azurerm_api_management_named_value.function_key]
}

resource "azapi_resource" "mcp_server" {
  type      = "Microsoft.ApiManagement/service/apis@2025-09-01-preview"
  name      = local.mcp_server_id
  parent_id = azurerm_api_management.health_assistant_mcp.id

  body = {
    properties = {
      type                 = "mcp"
      displayName          = "Health Assistant MCP Server"
      description          = "Workout, planning, physiometric, training-state, and agent-memory tools."
      path                 = local.mcp_server_id
      protocols            = ["https"]
      subscriptionRequired = false
    }
  }
}

resource "azapi_resource" "mcp_tool" {
  for_each  = var.mcp_tools
  type      = "Microsoft.ApiManagement/service/apis/tools@2025-09-01-preview"
  name      = each.key
  parent_id = azapi_resource.mcp_server.id

  body = {
    properties = {
      displayName = each.key
      description = each.value.description
      operationId = "${azurerm_api_management.health_assistant_mcp.id}/apis/${local.source_api_name}/operations/${each.value.operation_id}"
    }
  }

  depends_on = [azurerm_api_management_api.health_assistant_source]
}

resource "azurerm_api_management_api_policy" "mcp" {
  api_name            = local.mcp_server_id
  api_management_name = azurerm_api_management.health_assistant_mcp.name
  resource_group_name = var.resource_group_name
  xml_content         = <<-XML
    <policies>
      <inbound>
        <base />
        <validate-jwt header-name="Authorization" failed-validation-httpcode="401" failed-validation-error-message="Unauthorized. A valid Health Assistant MCP access token is required.">
          <openid-config url="https://login.microsoftonline.com/${var.tenant_id}/v2.0/.well-known/openid-configuration" />
          <audiences>
            <audience>${local.mcp_audience}</audience>
          </audiences>
          <required-claims>
            <claim name="scp" match="any">
              <value>${local.mcp_scope}</value>
            </claim>
            ${local.mcp_allowed_client_xml}
            ${local.mcp_allowed_user_xml}
          </required-claims>
        </validate-jwt>
        <rate-limit-by-key calls="60" renewal-period="60" counter-key="@(context.Request.IpAddress)" />
      </inbound>
      <backend>
        <base />
      </backend>
      <outbound>
        <base />
      </outbound>
      <on-error>
        <choose>
          <when condition="@(context.LastError != null && context.LastError.Source == &quot;validate-jwt&quot;)">
            <set-header name="WWW-Authenticate" exists-action="override">
              <value>Bearer resource_metadata="${azurerm_api_management.health_assistant_mcp.gateway_url}/.well-known/oauth-protected-resource", scope="${local.mcp_scope_uri}"</value>
            </set-header>
          </when>
        </choose>
        <base />
      </on-error>
    </policies>
  XML

  depends_on = [azapi_resource.mcp_server]
}

resource "azurerm_api_management_api" "oauth_metadata" {
  name                  = "oauth-protected-resource"
  resource_group_name   = var.resource_group_name
  api_management_name   = azurerm_api_management.health_assistant_mcp.name
  revision              = "1"
  display_name          = "MCP OAuth Protected Resource Metadata"
  path                  = ".well-known"
  protocols             = ["https"]
  subscription_required = false
}

resource "azurerm_api_management_api_operation" "oauth_metadata" {
  operation_id        = "get-oauth-protected-resource"
  api_name            = azurerm_api_management_api.oauth_metadata.name
  api_management_name = azurerm_api_management.health_assistant_mcp.name
  resource_group_name = var.resource_group_name
  display_name        = "Get OAuth Protected Resource Metadata"
  method              = "GET"
  url_template        = "/oauth-protected-resource"

  response {
    status_code = 200
    description = "OAuth protected resource metadata"
  }
}

resource "azurerm_api_management_api_operation_policy" "oauth_metadata" {
  operation_id        = azurerm_api_management_api_operation.oauth_metadata.operation_id
  api_name            = azurerm_api_management_api.oauth_metadata.name
  api_management_name = azurerm_api_management.health_assistant_mcp.name
  resource_group_name = var.resource_group_name
  xml_content         = <<-XML
    <policies>
      <inbound>
        <base />
        <return-response>
          <set-status code="200" reason="OK" />
          <set-header name="Content-Type" exists-action="override">
            <value>application/json</value>
          </set-header>
          <set-body>{"resource":"${azurerm_api_management.health_assistant_mcp.gateway_url}/${local.mcp_server_id}/mcp","authorization_servers":["https://login.microsoftonline.com/${var.tenant_id}/v2.0"],"scopes_supported":["${local.mcp_scope_uri}"],"bearer_methods_supported":["header"]}</set-body>
        </return-response>
      </inbound>
      <backend>
        <base />
      </backend>
      <outbound>
        <base />
      </outbound>
      <on-error>
        <base />
      </on-error>
    </policies>
  XML
}

resource "azurerm_monitor_diagnostic_setting" "apim" {
  name                       = "diag-apim-health-mcp-${var.suffix}"
  target_resource_id         = azurerm_api_management.health_assistant_mcp.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category_group = "allLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
