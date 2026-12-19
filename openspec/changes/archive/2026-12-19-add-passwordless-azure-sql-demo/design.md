# Design

## Context

See proposal.md for why. The closest existing demo is `azure-cosmos-db/keyless`: Bicep modules under `infra/`, the Microsoft Graph Bicep extension (`microsoftGraphV1`, configured in `bicepconfig.json`) to create an Entra security group with the deploying user as a member, `deployer().objectId` as the default member, a .NET 10 minimal API on a Linux App Service, and `azure.yaml` with one App Service service. This demo follows the same structure so readers recognise it.

What differs from Cosmos DB: Azure SQL permissions are not Azure role assignments. Database users and role memberships are T-SQL objects inside the database, so Bicep alone cannot grant them. Something has to connect to the database as an admin after provisioning.

## Goals / Non-Goals

**Goals:**
- Every identity, group and permission from the diagram exists after one `azd up`.
- The code stays small enough to read in one sitting: one API project, one SQL script, a handful of Bicep modules.
- The same API runs locally and in Azure without code or config changes beyond the server name.

**Non-Goals:**
- Least-privilege tuning beyond the three permission levels (admin, dev, app read/write, app read-only).
- Supporting tenants where the deploying user cannot create groups. The README says so instead.

## Decisions

### Groups in Bicep with the Microsoft Graph extension
Admins, Devs and App group are `Microsoft.Graph/groups` resources with fixed `uniqueName`s, like `developer-group.bicep` in the keyless demo. The deploying user (`deployer().objectId`) is added to Admins. App Service A and B system-assigned identities are added to App group as members. Devs gets members from an optional `developerPrincipalIds` array parameter (empty by default), because the deploying user is already an admin.
- Alternative: `az ad group create` in a hook. Rejected because the user chose infrastructure as code, and the keyless demo already uses the extension.

### System-assigned managed identities, one per App Service
Each App Service gets `identity.type: SystemAssigned`. Its principal ID feeds the App group membership (A, B) or C's own database user. The database user name is the App Service name, which is unique in Entra ID because App Service names are globally unique.
- Alternative: user-assigned identities like the keyless demo. Rejected because three extra resources add nothing to the message, and the sketch shows one identity per app that lives and dies with the app.

### Entra-only server with the Admins group as admin
`Microsoft.Sql/servers` with `administrators: { administratorType: 'ActiveDirectory', principalType: 'Group', login: <Admins name>, sid: <Admins id>, tenantId, azureADOnlyAuthentication: true }`. No `administratorLogin` or password is set at all.

### Database objects in a post-provision azd hook running sqlcmd
`azure.yaml` declares a `postprovision` hook (PowerShell for Windows, sh for posix) that:
1. adds a firewall rule for the deployer's current public IP,
2. runs `sqlcmd` (go-sqlcmd) with `--authentication-method ActiveDirectoryDefault` against the database, passing group and app names as sqlcmd variables to `infra/sql/setup.sql`.

`setup.sql` is idempotent (`IF NOT EXISTS` around each statement) and does:
- create table `dbo.Todos (Id uniqueidentifier, Title nvarchar(200), IsComplete bit, CreatedAt datetimeoffset)`,
- `CREATE USER [<App group>] FROM EXTERNAL PROVIDER` + `db_datareader`, `db_datawriter`,
- `CREATE USER [<Devs>] FROM EXTERNAL PROVIDER` + `db_datareader`, `db_datawriter`, `db_ddladmin`,
- `CREATE USER [<App Service C name>] FROM EXTERNAL PROVIDER` + `db_datareader` only.

The deploying user runs it, so Azure SQL resolves the names in Entra ID on the user's behalf. That needs no Directory Readers role on the server.
- Alternative: a Bicep `deploymentScripts` resource running as a managed identity in the Admins group. Rejected because it needs a storage account and container instance, and a service principal issuing `CREATE USER ... FROM EXTERNAL PROVIDER` needs the server identity in Directory Readers. More moving parts than the demo is about.
- Alternative: the app creates its own user at startup. Rejected because the app would need admin rights, which defeats the point.

### Allow Azure services firewall rule
A `0.0.0.0` firewall rule (`AllowAllWindowsAzureIps`) lets the App Services connect. Private endpoints are out of scope (see proposal), and the README says this rule is a demo shortcut.

### One API project, three azd services
`azure.yaml` lists services `app-a`, `app-b`, `app-c`, all with `project: ./src/Passwordless.Api` and `host: appservice`, matched to the App Services by the `azd-service-name` tag. All three run on one Linux App Service plan on the Free tier (F1). F1 needs no VM quota, which new subscriptions often lack for B1, as the keyless Cosmos DB demo found too. Always On is off, so apps sleep when idle and the first request wakes them.

### API: Microsoft.Data.SqlClient with Active Directory Default
Connection string from app settings: `Server=tcp:<server>.database.windows.net;Database=<db>;Authentication=Active Directory Default;Encrypt=True`. In App Service this resolves to the system-assigned identity. Locally it resolves to the `az login` user. No credentials in the string.

Endpoints:
- `GET /todos`, `POST /todos` with plain `SqlCommand` (no ORM, so readers see the SQL).
- `GET /whoami`: `SELECT SUSER_NAME(), USER_NAME()` plus the roles from `sys.database_role_members` for the current user and its groups (`IS_ROLEMEMBER` for the three fixed roles is enough).
- `GET /health`.
- A `SqlException` with number 229 (permission denied) maps to a 403 problem details response. That is what App Service C returns on `POST /todos`.

### Serverless database
`GP_S_Gen5_1` with auto-pause after 60 minutes, so a forgotten demo costs little. The first request after a pause takes up to a minute; the README mentions it.

## Risks / Trade-offs

- [The deployer's cached token was issued before they joined Admins, so the hook's first login lacks the group claim] → The hook retries a few times. If the login still fails, it tells the user to run `az logout`, `az login` and `azd hooks run postprovision`.
- [Graph group membership for new managed identities takes a moment to show up] → `CREATE USER` uses the group, not the members, so it does not wait on membership. Apps A and B may get login errors for a few minutes after the first deploy. The README says so.
- [Company tenants often block group creation for normal users] → Stated as a prerequisite in the README. Out of scope to work around.
- [The hook calls an external service to find the deployer's public IP] → Use one well-known endpoint (`https://api.ipify.org`), document it, and allow overriding with a `CLIENT_IP` environment variable.
- [`sqlcmd` (go-sqlcmd) is an extra local tool] → Listed in the README prerequisites with the install command. The hook fails with a clear message if it is missing.
- [Three App Services cost more than one] → They share one free F1 plan. `azd down --purge` removes everything.

## Open Questions

- Exact Bicep API versions for `Microsoft.Sql/servers` and `Microsoft.Web/sites`. Pick the latest stable ones at implementation time.

### Region: Sweden Central
At deploy time West Europe rejected new Azure SQL servers (`RegionDoesNotAllowProvisioning`), and the subscription had no App Service quota (B1 or F1) in Germany West Central. Sweden Central has both, and the other demos in this repo already run there. Readers can pick another region with `azd env set AZURE_LOCATION`.
