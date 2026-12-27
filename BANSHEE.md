# Banshee on the existing APIM gateway

This opt-in Terraform change pairs with the-rob-vault-app branch feature/banshee-weapon-sql. It reuses the existing Health Assistant APIM service, its Key Vault access and the shared .well-known API. It creates a distinct single-tenant Entra resource application, delegated weapons.read scope, REST source, MCP server, two tools and path-specific discovery operation. Health's audience, tools, OAuth document and user lists stay separate. No additional APIM service or database is provisioned.

The exposed surface is limited to GET /banshee-source/weapons and GET /banshee-source/weapons/{weaponHash}/sockets. Their backend base is the Vault Function's default HTTPS hostname plus /api/banshee. The MCP URL ends with /banshee-mcp/mcp. Existing direct legacy routes, login callbacks, health probes, inventory and write operations stay as they are. This change does not isolate the entire Function App at the network level.

## Access and deployment

With banshee_access omitted or null the gateway module is disabled and Banshee Function routes reject callers. For an approved rollout supply the following in an untracked environment file with real UUIDs.

```hcl
banshee_access = {
  user_object_ids        = ["<Entra user object ID>"]
  client_application_ids = ["<OAuth client application ID>"]
}
```

Both APIM paths check a delegated access token for the Banshee audience, tenant, scope, client and user. The REST policy removes caller authorization and code, overrides x-functions-key and adds x-banshee-gateway. The Function checks the second header against a Key Vault reference. This prevents an existing host key alone from granting direct access. Treat the shared APIM identity, Terraform state and the default Vault host key as sensitive. The default host key also grants access to legacy Function-key routes. Never log backend headers or expose them as tool arguments. After rotation refresh the host key in Key Vault through the approved infrastructure process and confirm both services resolve the new secret.

1. Review the Function changes and deploy through the existing controlled release workflow. Expect 403 with only the host key on the new routes. Check that legacy routes still behave normally.
2. Review an authenticated environment-specific Terraform plan before approving any apply. Check for unrelated changes, especially Health routing and the shared service. Enabling Banshee changes the Vault app settings and can restart the worker.
3. Use the connection output to configure the OAuth client with the Banshee delegated permission and grant the appropriate tenant consent. The client registration and redirect URIs are managed separately. Allowlisting an application ID alone does not grant consent.
4. Check the 401 challenge and path-specific metadata at /.well-known/oauth-protected-resource/banshee-mcp/mcp. Verify that the client follows that path rather than the Health root. Test denied users, clients, audiences and missing scopes on both APIs.
5. Verify tools/list shows only searchBansheeWeapons and getBansheeSockets. Call both and confirm matching manifest versions. Confirm the existing Health flow still works. Inspect actual worker peak memory and gateway latency before enabling broader traffic.

Local checks use `terraform init -backend=false`, `terraform validate` and an isolated `terraform test` from modules/banshee with mocked providers (tested on Terraform 1.12.2). These checks cannot confirm Azure policy deployment, OAuth consent, preview MCP support or live connectivity.

Microsoft references include [exposing REST operations as MCP tools](https://learn.microsoft.com/en-us/azure/api-management/export-rest-mcp-server) and [JWT policy configuration](https://learn.microsoft.com/en-us/azure/api-management/validate-jwt-policy).
