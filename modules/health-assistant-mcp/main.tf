terraform {
  required_providers {
    azuread = { source = "hashicorp/azuread" }
    random  = { source = "hashicorp/random" }
  }
}

locals {
  mcp_scope          = "mcp.access"
  mcp_identifier_uri = "api://health-assistant-mcp-${var.suffix}"
  mcp_scope_uri      = "${local.mcp_identifier_uri}/${local.mcp_scope}"
}

resource "random_uuid" "mcp_access_scope_id" {}

resource "azuread_application" "mcp" {
  display_name     = "health-assistant-mcp-${var.suffix}"
  sign_in_audience = "AzureADMyOrg"
  identifier_uris  = [local.mcp_identifier_uri, var.resource_url]

  api {
    requested_access_token_version = 2

    oauth2_permission_scope {
      id                         = random_uuid.mcp_access_scope_id.result
      admin_consent_description  = "Call Health Assistant MCP tools with delegated access."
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
