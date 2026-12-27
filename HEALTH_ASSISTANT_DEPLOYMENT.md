# Health Assistant Infrastructure Deployment Guide

## Overview

Terraform provisions these resources for Health Assistant.

- **Azure Storage Account** (dedicated for health data - separate from core infra)
- Seven application tables including `Workouts`, `WeeklyRollups`, `IngestionState`, `Physiometrics`, `OneDriveTokens`, `TrainingState` and `SourceIngestionState`. The worker initializes additional application tables.
  - Blob container for read-only backups with automatic lifecycle management
    - Moves to cool tier after 30 days
    - Deletes after 90 days
- **Azure Functions** (Python 3.13, Linux on the shared core App Service Plan)
  - HTTP endpoint and timer for OneDrive Personal sync (Microsoft Graph)
  - Daily timer trigger (2 AM UTC) for automated backups
  - Managed Identity for secure Key Vault access (secrets are Key Vault references)
  - Application Insights integration for monitoring
- **DNS CNAME** (`health.azure.barrimond.net`) pointing to Function App
- **Key Vault Secrets** for Withings API credentials
- **Native MCP** on the existing Function App with Entra, an explicit client allowlist and a single approved user
- **HealthSecurity** for request limits and single-use OAuth state, plus the **withings-webhooks** queue

## Deployment Steps

### 1. Deploy infrastructure with Terraform

Set `health_assistant_mcp_allowed_client_application_ids` and `health_assistant_mcp_allowed_user_object_ids` in the untracked production variables. Use exactly one user object ID. That identity is bound to the configured athlete. Remove the obsolete OpenAPI URL and publisher variables. Use `terraform init`, `terraform validate` and `terraform plan -var-file=environments/prod.tfvars`. Review targets and deletions before applying.

### MCP OAuth Setup

The existing Entra registration retains the same client ID, service principal, scope ID and delegated scope URI. The HTTPS MCP URL is also registered as an identifier.

```bash
terraform output health_assistant_mcp_server_url
terraform output health_assistant_mcp_oauth_protected_resource_url
terraform output health_assistant_mcp_resource_application_client_id
terraform output health_assistant_mcp_scope
```

Configure the approved public OAuth client for the exact ChatGPT redirect URI and delegated consent with PKCE. Use the emitted endpoint for Streamable HTTP and verify the 401 discovery challenge, resource URL and all 18 tools. The [application guide](https://github.com/rbarrimond/health_assistant/blob/main/docs/devops/MCP_GATEWAY_DESIGN.md) documents the worker’s validation and rate limits. Keep the gateway available during migration until the replacement is verified.

### 2. Deploy the Function App

The [Health workflow](https://github.com/rbarrimond/health_assistant/blob/main/.github/workflows/deploy.yml) runs tests on Python 3.13 and deploys through Oryx. Verify `/api/health` and native MCP discovery independently. The app packages the semantic OpenAPI file. Terraform no longer downloads it.

### 3. Authorize providers

Use the protected `GET /api/onedrive/authorize` or `GET /api/withings/authorize` with an operator Function key header. Follow the returned URL within ten minutes. Browser callbacks require a single-use state. Tokens are stored in provider-specific tables. Withings HEAD verification and linked notifications use `/api/withings/webhook`. Monitor `withings-webhooks-poison` for failed syncs. See [backend setup](https://github.com/rbarrimond/health_assistant/blob/main/docs/devops/BACKENDS.md).

## Monitoring & Observability

### Application Insights (built-in)

Automatically logs:

- Function execution metrics (duration, invocation count, errors)
- Runtime performance and queue failures
- Dependency calls (Table Storage, Key Vault)

View in Azure Portal:

```text
Resource Group: rg-core-prod-xxxx
Resource: appi-core-prod-xxxx (Application Insights)
```

### Daily Backup Logs

Check backup export success/failure:

```bash
# View last 10 backups in blob storage
az storage blob list \
  --account-name sthealthprodxxxx \
  --container-name backups \
  --num-results 10
```

## Troubleshooting

- For a failed deployment inspect the Health Assistant GitHub Actions job and Functions deployment logs. Check that Azure indexed the HTTP, timer and queue triggers.
- If storage fails, check `AzureWebJobsStorage`, Key Vault references and storage network access. Confirm that the `backups` container exists and verify actual backup timestamps.
- Check the configured redirect URI against each provider registration. Reissue the authorization link after a failed code exchange. Never log codes, keys, tokens or full callback URLs.
- Check the named resource and scope before authorizing a new MCP client. A connector configured against a retired URL needs to be reconnected at the native URL.
