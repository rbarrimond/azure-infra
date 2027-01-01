terraform {
  required_providers {
    azuread = { source = "hashicorp/azuread" }
    random  = { source = "hashicorp/random" }
  }
}

locals {
  scope      = "manifest.read"
  identifier = "api://${var.tenant_id}/banshee-${var.suffix}"
}

# Preserve both published permission IDs and existing client consents.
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
      id                         = "bda8be19-8eb2-46b2-a442-fc2c29146c9a"
      type                       = "Admin"
      enabled                    = true
      value                      = "inventory.write"
      admin_consent_display_name = "Move and equip linked Destiny inventory"
      admin_consent_description  = "Allow Rahool to move and equip items for the configured linked owner."
    }
    oauth2_permission_scope {
      id                         = "90b77ec6-1d34-4388-86d5-843fc5375d0e"
      type                       = "User"
      enabled                    = true
      value                      = "inventory.read"
      admin_consent_display_name = "Read linked Destiny inventory"
      admin_consent_description  = "Read the linked owner’s vault, equipment, stats and socket choices."
      user_consent_display_name  = "Read linked Destiny inventory"
      user_consent_description   = "Read my linked vault, equipment, stats and socket choices."
    }
    oauth2_permission_scope {
      id                         = "8dbfb0fd-5a93-461e-99b9-67200de4c258"
      type                       = "User"
      enabled                    = true
      value                      = "query.read"
      admin_consent_display_name = "Run read-only Banshee catalog queries"
      admin_consent_description  = "Read weapon and armor definitions and run bounded SQL on the public manifest catalog."
      user_consent_display_name  = "Run read-only Banshee catalog queries"
      user_consent_description   = "Read weapon and armor definitions and run bounded SQL on the public manifest catalog."
    }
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
    oauth2_permission_scope {
      id                         = random_uuid.scope.result
      type                       = "User"
      enabled                    = true
      value                      = "weapons.read"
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
