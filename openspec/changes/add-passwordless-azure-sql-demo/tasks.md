# Tasks

## 1. Scaffold

- [ ] 1.1 Create `azure-sql-database/passwordless/` with `infra/`, `infra/modules/`, `infra/sql/`, `src/` and a `.gitignore` copied from `azure-cosmos-db/keyless`, and verify the folders exist
- [ ] 1.2 Add `infra/bicepconfig.json` with the `microsoftGraphV1` extension and `infra/main.bicepparam` reading `AZURE_ENV_NAME`, and verify `az bicep build --file infra/main.bicep` finds the extension once main.bicep exists

## 2. Entra groups and SQL server (Bicep)

- [ ] 2.1 Add `modules/entra-group.bicep` (security group with `uniqueName` and an `append` member list) and verify it builds with `az bicep build`
- [ ] 2.2 Add `modules/sql.bicep`: logical server with the Admins group as Microsoft Entra admin and `azureADOnlyAuthentication: true`, no admin login or password, the `AllowAllWindowsAzureIps` firewall rule, and a serverless `GP_S_Gen5_1` database with 60-minute auto-pause. Verify it builds and that the compiled JSON has no `administratorLogin` or password
- [ ] 2.3 Wire Admins (deployer as member), Devs (`developerPrincipalIds` parameter, empty by default) and the SQL module into `main.bicep`, and verify `az deployment group what-if` against a test resource group shows the server, database and groups

## 3. App Services (Bicep)

- [ ] 3.1 Add `modules/app-service.bicep` for one Linux .NET 10 App Service with a system-assigned identity, the `azd-service-name` tag, `/health` health check and a `ConnectionStrings__Todos` app setting with `Authentication=Active Directory Default` and no credentials. Verify it builds
- [ ] 3.2 In `main.bicep`, add one B1 Linux plan and App Services A, B and C, create the App group with A's and B's principal IDs as members, and output the three URLs, the server FQDN, the database name, the App group and Devs group names and App Service C's name for the hook. Verify `what-if` shows three sites on one plan and the App group with two members
- [ ] 3.3 Add `azure.yaml` with services `app-a`, `app-b`, `app-c` pointing at `./src/Passwordless.Api`, and verify `azd provision --preview` (or `azd show` after provisioning) lists all three services

## 4. Database objects (post-provision hook)

- [ ] 4.1 Write `infra/sql/setup.sql`: idempotent creation of `dbo.Todos`, the App group user (`db_datareader`, `db_datawriter`), the Devs user (`db_datareader`, `db_datawriter`, `db_ddladmin`) and App Service C's user (`db_datareader` only), using sqlcmd variables for the names. Verify it runs twice in a row without errors
- [ ] 4.2 Write `infra/hooks/postprovision.ps1` and `postprovision.sh`: check that `sqlcmd` is installed, add a firewall rule for the deployer's public IP (`CLIENT_IP` overrides the lookup), refresh the Azure SQL token, and run `setup.sql` with `--authentication-method ActiveDirectoryDefault`. Register both in `azure.yaml` and verify `azd hooks run postprovision` succeeds on Windows
- [ ] 4.3 Verify SQL logins are rejected: `sqlcmd` with `-U`/`-P` against the server fails with an Entra-only authentication error

## 5. Todo API (.NET 10)

- [ ] 5.1 Create `src/Passwordless.Api` (minimal API, `Microsoft.Data.SqlClient`) with `GET /health` and the connection string from configuration, and verify `dotnet build` succeeds
- [ ] 5.2 Add `GET /todos` and `POST /todos` with plain `SqlCommand`, and verify locally against the deployed database (after `az login`, as a member of Admins) that a POST shows up in the next GET
- [ ] 5.3 Add `GET /whoami` returning `SUSER_NAME()`, `USER_NAME()` and membership in `db_datareader`, `db_datawriter` and `db_ddladmin`, and verify it locally
- [ ] 5.4 Map `SqlException` number 229 to a 403 problem details response, and verify it by calling the API locally as a test identity with read-only rights or after deploy against App Service C
- [ ] 5.5 Add `requests.http` with calls to all endpoints for the three apps, and verify each request in it runs

## 6. End-to-end check

- [ ] 6.1 Run `azd up` in a fresh environment and verify it finishes without manual steps and prints the three URLs
- [ ] 6.2 Verify App Service A and B: `GET /todos` and `POST /todos` succeed, and `/whoami` shows read and write access through the App group
- [ ] 6.3 Verify App Service C: `GET /todos` succeeds, `POST /todos` returns 403 problem details, and `/whoami` shows `db_datareader` only
- [ ] 6.4 Verify no secrets: App Service settings, `azure.yaml`, Bicep outputs and the `.azure/` env file contain no password, key or credential
- [ ] 6.5 Run `azd down --purge` and verify the resource group is gone. Note in the README that the Entra groups stay in the tenant and how to delete them

## 7. Documentation

- [ ] 7.1 Write `azure-sql-database/passwordless/README.md` in the keyless demo's style: blog post link (placeholder until the post is published), one-paragraph summary, solution overview diagram, prerequisites (Azure Developer CLI, Azure CLI, go-sqlcmd, rights to create Entra groups), Run and Clean up, and the known delays (group membership, serverless resume). Verify every command in it was run in task group 6
- [ ] 7.2 Copy the solution overview diagram (`passwordless-azure-sql-database.png` from the blog repo) into the demo folder and verify it renders in the README
- [ ] 7.3 Add the demo row to the table in the root `README.md` (Azure SQL Database · Passwordless with Microsoft Entra ID · blog post · Bicep · .NET 10 · App Service) and verify the links resolve

## Workflow follow-up

- Archive the change with the OpenSpec archive workflow once the demo is deployed and checked, so `openspec/specs/azure-sql-database/passwordless/spec.md` becomes the demo's living spec.
- Update the blog post link in both READMEs when the post is published.
