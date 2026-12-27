terraform {
  required_providers {
    azapi   = { source = "Azure/azapi" }
    azuread = { source = "hashicorp/azuread" }
    azurerm = { source = "hashicorp/azurerm" }
    random  = { source = "hashicorp/random" }
  }
}

locals {
  server_id    = "banshee-mcp"
  mcp_url      = "${var.gateway_url}/${local.server_id}/mcp"
  metadata_url = "${var.gateway_url}/.well-known/oauth-protected-resource/${local.server_id}/mcp"
  scope        = "weapons.read"
  identifier   = "api://${var.tenant_id}/banshee-${var.suffix}"
  scope_uri    = "${local.identifier}/${local.scope}"
  paging = {
    limit  = "Page size, 1 to 200. Defaults to 50."
    offset = "Start from nextOffset in the previous response."
  }
  operations = {
    searchBansheeWeapons = {
      path        = "/weapons"
      title       = "Search Banshee weapons"
      description = "Search weapon definitions by name, type, damage or exact random perk names. Two perks require different sockets. Results do not prove ownership or current drops."
      params = merge(local.paging, {
        name   = "Weapon name substring."
        type   = "Exact display type, for example Hand Cannon."
        damage = "Exact damage type, for example Arc."
        perk   = "Exact name of a rollable random plug."
        perk2  = "Second random plug in a different socket. Requires perk."
      })
    }
    getBansheeSockets = {
      path        = "/weapons/{weaponHash}/sockets"
      title       = "Inspect Banshee weapon sockets"
      description = "Inspect a weapon definition's socket options, sources, roll flags, whitelist checks and sandbox effects by unsigned hash."
      params = merge(local.paging, {
        source = "One of initial, intrinsic, inline, random or reusable."
        slot   = "Zero-based socket index. Entry and intrinsic blocks are distinct."
        plug   = "Exact plug display name."
      })
    }
  }
}

resource "random_uuid" "scope" {}

resource "azuread_application" "banshee" {
  display_name     = "banshee-mcp-${var.suffix}"
  sign_in_audience = "AzureADMyOrg"
  identifier_uris  = [local.identifier]
  api {
    requested_access_token_version = 2
    oauth2_permission_scope {
      id                         = random_uuid.scope.result
      type                       = "User"
      enabled                    = true
      value                      = local.scope
      admin_consent_display_name = "Read Banshee weapon definitions"
      admin_consent_description  = "Search weapon definitions and inspect sockets and perks."
      user_consent_display_name  = "Read Banshee weapon definitions"
      user_consent_description   = "Search weapon definitions and inspect sockets and perks."
    }
  }
}

resource "azuread_service_principal" "banshee" {
  client_id = azuread_application.banshee.client_id
}

data "azurerm_function_app_host_keys" "vault" {
  name                = var.function_name
  resource_group_name = var.resource_group_name
}

resource "azurerm_key_vault_secret" "function_key" {
  name         = "banshee-apim-function-key"
  key_vault_id = var.key_vault_id
  value        = data.azurerm_function_app_host_keys.vault.default_function_key
}

resource "azurerm_api_management_named_value" "credential" {
  for_each = {
    banshee-function-key   = azurerm_key_vault_secret.function_key.versionless_id
    banshee-gateway-secret = var.gateway_secret_id
  }
  name                = each.key
  display_name        = each.key
  resource_group_name = var.resource_group_name
  api_management_name = var.apim_name
  secret              = true
  value_from_key_vault {
    secret_id = each.value
  }
}

resource "azurerm_api_management_api" "source" {
  name                  = "banshee-source"
  display_name          = "Banshee read-only catalog"
  path                  = "banshee-source"
  resource_group_name   = var.resource_group_name
  api_management_name   = var.apim_name
  revision              = "1"
  protocols             = ["https"]
  subscription_required = false
  service_url           = "https://${var.function_host}/api/banshee"
}

resource "azurerm_api_management_api_operation" "read" {
  for_each            = local.operations
  api_name            = azurerm_api_management_api.source.name
  api_management_name = var.apim_name
  resource_group_name = var.resource_group_name
  operation_id        = each.key
  display_name        = each.value.title
  description         = each.value.description
  method              = "GET"
  url_template        = each.value.path

  dynamic "template_parameter" {
    for_each = each.key == "getBansheeSockets" ? [1] : []
    content {
      name        = "weaponHash"
      type        = "string"
      required    = true
      description = "Unsigned weapon definition hash in decimal."
    }
  }
  request {
    dynamic "query_parameter" {
      for_each = each.value.params
      content {
        name        = query_parameter.key
        type        = contains(["slot", "offset", "limit"], query_parameter.key) ? "integer" : "string"
        required    = false
        description = query_parameter.value
      }
    }
  }
  response {
    status_code = 200
    description = "Manifest version, result rows and nextOffset for pagination."
    representation {
      content_type = "application/json"
    }
  }
  depends_on = [azurerm_api_management_api_policy.source]
}

resource "azapi_resource" "server" {
  type      = "Microsoft.ApiManagement/service/apis@2025-09-01-preview"
  name      = local.server_id
  parent_id = var.apim_id
  body = {
    properties = {
      type                 = "mcp"
      displayName          = "Banshee"
      description          = "Read-only Destiny 2 weapon, socket, plug and perk catalog."
      path                 = local.server_id
      protocols            = ["https"]
      subscriptionRequired = false
    }
  }
}

resource "azapi_resource" "tool" {
  for_each  = local.operations
  type      = "Microsoft.ApiManagement/service/apis/tools@2025-09-01-preview"
  name      = each.key
  parent_id = azapi_resource.server.id
  body = {
    properties = {
      displayName = each.key
      description = each.value.description
      operationId = azurerm_api_management_api_operation.read[each.key].id
    }
  }
  depends_on = [azurerm_api_management_api_policy.server]
}

output "connection" {
  value = {
    server   = local.mcp_url
    metadata = local.metadata_url
    audience = azuread_application.banshee.client_id
    scope    = local.scope_uri
  }
}
