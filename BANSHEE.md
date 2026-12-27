# Banshee MCP on the Vault Function App

[Vault application PR](https://github.com/rbarrimond/the-rob-vault-app/pull/1) · [Microsoft Entra claims validation](https://learn.microsoft.com/en-us/entra/identity-platform/claims-validation) · [MCP authorization](https://modelcontextprotocol.io/specification/latest/basic/authorization)

The Vault worker serves four read-only tools directly over Streamable HTTP. Banshee has its own single-tenant Entra resource, v2 access tokens, delegated `manifest.read` and `weapons.read` scopes and explicit user and client allowlists. It has no dependency on API Management, Health Assistant, a gateway credential, or an exported Function host key. The hostname is the existing Vault app's default HTTPS hostname.

Entra must recognize both the `api://` scope prefix and the exact HTTPS MCP resource as identifiers of the same application. A missing identifier can cause `AADSTS9010010` before consent. For ChatGPT use the callback URL shown for this specific connection and enable S256 PKCE for the public client. Request the delegated scope and `offline_access` for renewal.

## Delegated permissions

Both permissions are permanent. Keep the existing IDs and remove any migration phase override from deployment inputs. The worker setting and default output use `manifest.read`. Configure limited clients to request only the same URI ending in `/weapons.read`. A token with both permissions gets the full catalog.

Verify weapon-only tokens can list and call both weapon tools and cannot invoke either armor tool directly. Verify manifest tokens can list and use all four tools. Keep the user and client allowlists in place.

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
4. After approved deployment use `terraform output -json banshee`. For full access, assign and consent to the emitted delegated scope for the client. Allowlisting an ID alone grants no OAuth permission. Register the emitted URL as an OAuth MCP server. The authority is the tenant-specific Entra v2 issuer. The audience is the Banshee application ID.
5. Verify the 401 bearer challenge and public protected resource document. Its resource must equal the MCP URL. Sign in and reconnect. Confirm denial for wrong tenant, audience, client, user, missing delegated scope and app-only tokens. A Function key alone must fail. Verify `tools/list` exposes only `searchBansheeWeapons`, `getBansheeSockets`, `searchBansheeArmor` and `getBansheeArmorSockets`. Search for a Hand Cannon and pass the returned weapon_hash as weaponHash to the socket tool. Confirm matching manifest versions and inspect peak worker memory during refresh.

## Operations

The app receives tenant ID, audience, full delegated scope URI, comma-separated user and client IDs and the table name. It uses its existing storage connection. Keep tokens, user IDs and environment files out of logs and source control. Authentication is scoped to the new MCP handler. Global App Service sign-in would affect existing callbacks.

For a reversible rollback, disable the connector and restore the prior application package. Review the plan before setting the variable back to null. Applying that change removes the Banshee application, service principal, scope and rate table. Re-enabling later can require new client grants. Leave the shared Vault storage account and Health resources intact.

For offline validation run `terraform init -backend=false` and `terraform validate` at the root in a clean checkout. Run `terraform init -backend=false` and `terraform test` inside `modules/banshee`. The mocked identity plan cannot establish live consent or client connectivity.
