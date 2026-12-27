terraform {
  required_providers {
    azuread = { source = "hashicorp/azuread" }
    random  = { source = "hashicorp/random" }
  }
}

locals {
  scope      = var.scope_phase == "prepare" ? "weapons.read" : "manifest.read"
  identifier = "api://${var.tenant_id}/banshee-${var.suffix}"
}

# Keep the original permission ID available for staged upgrades and rollback.
resource "random_uuid" "scope" {}
resource "random_uuid" "manifest" {}

resource "azuread_application" "banshee" {
  display_name     = "banshee-mcp-${var.suffix}"
  sign_in_audience = "AzureADMyOrg"
  # ChatGPT sends the HTTPS resource and requests the api:// delegated scope.
  identifier_uris = [local.identifier, var.resource_url]
  api {
    requested_access_token_version = 2
    oauth2_permission_scope {
      id                         = random_uuid.manifest.result
      type                       = "User"
      enabled                    = true
      value                      = "manifest.read"
      admin_consent_display_name = "Read Banshee weapon and armor definitions"
      admin_consent_description  = "Search weapon and armor definitions and inspect sockets, perks, mods and set bonuses."
      user_consent_display_name  = "Read Banshee weapon and armor definitions"
      user_consent_description   = "Search weapon and armor definitions and inspect sockets, perks, mods and set bonuses."
    }
    dynamic "oauth2_permission_scope" {
      for_each = var.scope_phase == "manifest" ? [] : [1]
      content {
        id                         = random_uuid.scope.result
        type                       = "User"
        enabled                    = var.scope_phase != "disable"
        value                      = "weapons.read"
        admin_consent_display_name = "Read Banshee weapon definitions"
        admin_consent_description  = "Search weapon definitions and inspect sockets and perks."
        user_consent_display_name  = "Read Banshee weapon definitions"
        user_consent_description   = "Search weapon definitions and inspect sockets and perks."
      }
    }
  }
}

resource "azuread_service_principal" "banshee" {
  client_id = azuread_application.banshee.client_id
}

output "settings" {
  description = "Public Entra configuration for the Vault worker. No application credentials."
  value = {
    BANSHEE_TENANT_ID = var.tenant_id
    BANSHEE_AUDIENCE  = azuread_application.banshee.client_id
    BANSHEE_SCOPE     = "${local.identifier}/${local.scope}"
    BANSHEE_USERS     = join(",", sort(tolist(var.access.user_object_ids)))
    BANSHEE_CLIENTS   = join(",", sort(tolist(var.access.client_application_ids)))
  }
}
