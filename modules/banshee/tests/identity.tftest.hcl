mock_provider "azuread" {
  mock_resource "azuread_application" {
    override_during = plan
    defaults = {
      client_id = "11111111-1111-1111-1111-111111111111"
    }
  }
}
mock_provider "random" {}

variables {
  access = {
    user_object_ids        = ["22222222-2222-2222-2222-222222222222"]
    client_application_ids = ["33333333-3333-3333-3333-333333333333"]
  }
  suffix    = "test"
  tenant_id = "44444444-4444-4444-4444-444444444444"
}

run "delegated_identity" {
  command = plan
  assert {
    condition = azuread_application.banshee.sign_in_audience == "AzureADMyOrg" && (
      one(azuread_application.banshee.api).requested_access_token_version == 2 &&
      one(one(azuread_application.banshee.api).oauth2_permission_scope).value == "weapons.read" &&
      one(one(azuread_application.banshee.api).oauth2_permission_scope).type == "User"
    )
    error_message = "Expose a single delegated v2 scope in one tenant."
  }
  assert {
    condition = output.settings == {
      BANSHEE_AUDIENCE  = "11111111-1111-1111-1111-111111111111"
      BANSHEE_TENANT_ID = var.tenant_id
      BANSHEE_USERS     = "22222222-2222-2222-2222-222222222222"
      BANSHEE_CLIENTS   = "33333333-3333-3333-3333-333333333333"
      BANSHEE_SCOPE     = "api://${var.tenant_id}/banshee-test/weapons.read"
    }
    error_message = "Only the independent Banshee authorization settings belong in the worker."
  }
}
