# Banshee MCP on the Vault Function App

[Vault application PR](https://github.com/rbarrimond/the-rob-vault-app/pull/1) · [Microsoft Entra claims validation](https://learn.microsoft.com/en-us/entra/identity-platform/claims-validation) · [MCP authorization](https://modelcontextprotocol.io/specification/latest/basic/authorization)

The Vault worker serves up to eight read-only tools directly over Streamable HTTP. Banshee has its own single-tenant Entra resource, v2 access tokens, delegated `query.read`, `manifest.read` and `weapons.read` scopes and explicit user and client allowlists. It has no dependency on API Management, Health Assistant, a gateway credential, or an exported Function host key. The hostname is the existing Vault app's default HTTPS hostname.

Entra must recognize both the `api://` scope prefix and the exact HTTPS MCP resource as identifiers of the same application. A missing identifier can cause `AADSTS9010010` before consent. For ChatGPT use the callback URL shown for this specific connection and enable S256 PKCE for the public client. Request the delegated scope and `offline_access` for renewal.

## Delegated permissions

All three permissions are permanent. Keep the existing IDs and remove any migration phase override from deployment inputs. The worker setting and default output use `manifest.read`. Configure limited clients to request only the same URI ending in `/weapons.read`. The sql_scope output is for analytical clients. Register that permission and obtain individual consent separately. The broadest granted scope wins.

The [MCP server](https://github.com/rbarrimond/the-rob-vault-app/blob/master/VaultSentinelPlatform/api/banshee_mcp.py) applies the same permissions to discovery (`tools/list`) and direct invocation (`tools/call`). The table assumes a valid delegated token and an allowlisted user and client.

| Tool | Purpose | `weapons.read` only | `manifest.read` with or without `weapons.read` | `query.read` |
| --- | --- | --- | --- | --- |
| `searchBansheeWeapons` | Search weapon definitions | Allow | Allow | Allow |
| `getBansheeSockets` | Inspect weapon sockets, perks and base stats | Allow | Allow | Allow |
| `calculateBansheeWeaponStats` | Calculate theoretical or equipped weapon stats | Allow | Allow | Allow |
| `searchBansheeArmor` | Search armor definitions | Deny | Allow | Allow |
| `getBansheeArmorSockets` | Inspect armor sockets, mods and set bonuses | Deny | Allow | Allow |
| `getBansheeUpgradeCosts` | Look up weapon or armor material requirements | Deny | Allow | Allow |
| `getBansheeSchema` | Inspect catalog schema | Deny | Deny | Allow |
| `queryBanshee` | Run bounded read-only catalog SQL | Deny | Deny | Allow |

`getBansheeUpgradeCosts` requires `manifest.read` or `query.read` even for a weapon hash. The server checks permission for the combined tool before evaluating the item. A token without any of these scopes is rejected.

## New installation

1. Deploy the companion application with Banshee disabled. With `banshee_access` omitted or null the new paths return 404. Smoke-test existing `/api/health`, Bungie callbacks, key-protected routes and timer behavior. Deploy the new host.json and application together.
2. Register or select the OAuth client in the same tenant. Configure the actual connector's redirect URIs and authorization code flow with PKCE. Keep confidential client credentials in the client. Do not use the resource application as the client. Configure the following in an untracked environment file, replacing the example IDs with the intended **user object ID** and **client application ID**.

```hcl
banshee_access = {
  user_object_ids        = ["<user-object-uuid>"]
  client_application_ids = ["<client-application-uuid>"]
}
```

3. Review `terraform plan -var-file=environments/prod.tfvars`. Expect an application, service principal, scope UUID, one BansheeLimits table in existing Vault storage and an update to the existing Vault worker. The app settings change can restart that worker. Review other changes separately. The Azure Table keeps one row per user object ID for the 60 POSTs per minute limit. Requests fail closed if the counter store is unavailable.
4. After approved deployment use `terraform output -json banshee`. For SQL access, assign and consent to `sql_scope` for the client. Allowlisting an ID alone grants no OAuth permission. Register the emitted URL as an OAuth MCP server. The authority is the tenant-specific Entra v2 issuer. The audience is the Banshee application ID.
5. Verify the 401 bearer challenge and public protected resource document. Its resource must equal the MCP URL. Sign in and reconnect. Confirm denial for wrong tenant, audience, client, user, missing delegated scope and app-only tokens. A Function key alone must fail. Keep the user and client allowlists in place for the following checks.
6. With only `weapons.read`, verify that `tools/list` returns exactly the three allowed weapon tools. Search for a Hand Cannon and pass its `weapon_hash` as `weaponHash` to both the socket and stat tools. Confirm that direct calls to both armor tools and the upgrade tool fail, including an upgrade request with a weapon `itemHash`.
7. With `manifest.read`, verify that all six tools appear and can be called. Repeat the weapon checks, search for armor, pass `armor_hash` as `armorHash` to the armor socket tool and use either equipment hash as `itemHash` for upgrade costs. Check that a token carrying both scopes has the same access. Use the [application examples](https://github.com/rbarrimond/the-rob-vault-app/blob/master/docs/banshee.md) for sample inputs. Confirm matching manifest versions and inspect peak worker memory during refresh.

8. With `query.read`, renew the token and refresh the connector. Confirm all eight tools and check [the SQL example and evaluation reports](https://github.com/rbarrimond/the-rob-vault-app/blob/master/docs/banshee-sql.md). Verify both narrower tiers deny both analytical tools.

## Verify Rahool inventory visibility

Refresh the connected client's tool catalog after a schema deployment. Using an owner connection with `inventory.read`, select one tiered item and call `searchRahoolInventory` through the live connector.

1. Verify the default summary returns the numeric `gearTier`, the rarity label in `tier`, and the shared freshness fields. Use summary for ordinary browsing and location checks.
2. Request `detail: "analysis"` on the same instance and verify its live stats and sockets. Use analysis for gear and build decisions.
3. Request `detail: "full"` only to check raw item data or diagnose a discrepancy. With two successive deeper reads inside the cache window, compare `itemDetailsCheckedAt` to verify the supplemental read was reused.
4. Check that legacy `details: true` still returns the cached detail fields. Verify post-write read deferral against an existing confirmed receipt or in a test fixture.

Keep `refresh` off for routine checks. Use `sourceMintedAt`, `pendingWriteCount` and `nextCheckAt` to distinguish cache freshness from Bungie read catch-up. The [application visibility contract](https://github.com/rbarrimond/the-rob-vault-app/blob/master/docs/banshee.md#rahool-cached-account-reads) describes the fields and page limits.

## Operations

The app receives tenant ID, audience, full delegated scope URI, comma-separated user and client IDs and the table name. It uses its existing storage connection. Keep tokens, user IDs and environment files out of logs and source control. Authentication is scoped to the new MCP handler. Global App Service sign-in would affect existing callbacks.

For a reversible rollback, disable the connector and restore the prior application package. Review the plan before setting the variable back to null. Applying that change removes the Banshee application, service principal, scope and rate table. Re-enabling later can require new client grants. Leave the shared Vault storage account and Health resources intact.

For offline validation run `terraform init -backend=false` and `terraform validate` at the root in a clean checkout. Run `terraform init -backend=false` and `terraform test` inside `modules/banshee`. The mocked identity plan cannot establish live consent or client connectivity.
