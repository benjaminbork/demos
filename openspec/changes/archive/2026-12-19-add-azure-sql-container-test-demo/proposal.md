# Proposal

## Why

The upcoming post "Why use the Azure SQL Database container image" on benjaminbork.com needs a demo that shows the new image (`mcr.microsoft.com/mssql/azure-sql-db-server`, public preview) doing its main job: running integration tests against the Azure SQL Database engine, on a laptop and in CI, without a database in Azure. Until now, tests for apps that target Azure SQL Database ran against the SQL Server image or a real Azure database. The container runs the same engine as the cloud service, for free. To make that point concrete, the same app also runs in Azure on a real Azure SQL Database: tested against the container, deployed to the service.

## What Changes

- New demo folder `azure-sql-database/container-integration-tests`.
- A small .NET 11 minimal API for todos with four operations: create, read one, update and delete. It uses EF Core with `UseAzureSql` and applies its migrations when it starts, so the same startup code creates the table in the test container and in Azure.
- An xUnit test project with four integration tests, one per operation. Each test calls the API over HTTP through `WebApplicationFactory`, and the API talks to the Azure SQL Database container that Testcontainers starts.
- Bicep and `azd` that deploy the API to an App Service on the Free tier with a Basic (5 DTU) Azure SQL Database. The App Service signs in to the database with its managed identity; the server allows Microsoft Entra authentication only. A postprovision hook creates the database user for the App Service; the table comes from the API's migrations on its first start. `azd up` deploys it from the reader's machine, `azd down --purge` removes it.
- An Azure DevOps pipeline (`azure-pipelines.yml` in the demo folder) that runs the same `dotnet test` on a Microsoft-hosted Ubuntu agent, to show the container works in CI as it does on a laptop. The pipeline works against a private Azure Repos Git repository (`azure-sql-container-integration-tests` in the project `Demos` of the personal organization `benjaminbork`), with the demo folder's contents at the repository root. For readers, the same files are also published to the public GitHub `demos` repository like every other demo. The pipeline only tests, it does not deploy.
- A short README in the demo folder: the blog post link, the solution overview image and the two `azd` commands. The explanations live in the blog post. The root README's demo table gets a row that links the demo and the blog post.

Four deliberate exceptions to the repo's defaults:

- **SQL authentication inside the container**: the container signs in with `sa` and a password that the tests generate at random for each run. The password exists only for the lifetime of a throwaway container and is never stored in a file, a variable group or the repo. Microsoft Entra authentication in the container needs an app registration and a certificate, which would bury the post's message. In Azure, the app uses its managed identity and no password.
- **The app can change its own schema**: to migrate at startup, the App Service's database user gets `db_ddladmin` next to read and write. A production app would apply migrations in a separate step with a separate identity; the blog post says so.
- **Azure Repos for the pipeline, GitHub for readers**: the other demos live only on GitHub. This one's pipeline works against a private Azure Repos repository, as in the post's architecture diagram; the files are copied to GitHub when the post is published, so readers can open them.
- **.NET 11 instead of .NET 10**: the repo's default is .NET 10 (LTS). This demo uses .NET 11, the current release, so the post shows the newest stack. .NET 11 is a Standard Term Support release.

Out of scope: a separate migration step during deployment (migration scripts or bundles), a deployment from the pipeline (and with it any Azure service connection), Microsoft Entra authentication in the container, Microsoft Entra groups for database access, more than one App Service, a UI, a list endpoint, input validation tests, tests beyond the four CRUD cases, tests against the Azure database, GitHub Actions, and self-hosted agents.

## Capabilities

### New Capabilities

- `azure-sql-database/container-integration-tests`: the demo that runs integration tests for a todo API against the Azure SQL Database container on a local machine and in an Azure DevOps pipeline, and deploys the same API to App Service with Azure SQL Database.

### Modified Capabilities

None.

## Impact

- New files in the Azure Repos repository: the API in `src/`, the tests in `tests/`, Bicep and hooks in `infra/`, `azure.yaml`, `azure-pipelines.yml`, the README and `solution-overview.svg`. Locally the repository is checked out at `azure-sql-database/container-integration-tests` inside the `demos` clone and listed in that clone's `.git/info/exclude`. When the post is published, the same files (without `.git`) go to that folder of the GitHub `demos` repository, with one row in its root `README.md`.
- Azure: a resource group with an App Service plan (F1) and App Service, an Azure SQL logical server and a Basic database. Costs about 5 USD a month for the database while it exists; the App Service plan is free. Deploying needs the Azure Developer CLI, the Azure CLI signed in, and go-sqlcmd for the hook.
- Azure DevOps: the private project `Demos` in the organization `benjaminbork`, the Git repository `azure-sql-container-integration-tests`, a pipeline created from the YAML and a build validation policy on `main`. Claude creates them with the `az devops` CLI. The pipeline needs no variable group, no secret and no service connection. An organization without a Microsoft-hosted parallel job must request the free grant before the first run.
- Local requirements for the tests: .NET 11 SDK and a container runtime running Linux containers (Docker, Podman or similar) with at least 2 CPUs and 4 GB of memory.
- New NuGet dependencies: `Testcontainers.MsSql`, `Microsoft.AspNetCore.Mvc.Testing`, xUnit, `Microsoft.EntityFrameworkCore.SqlServer` and `Microsoft.EntityFrameworkCore.Design` (for creating migrations, both 11.0.x) in the API, and `Microsoft.Data.SqlClient.Extensions.Azure` so it can sign in with `Active Directory Default` in Azure (as in the passwordless demo). The `dotnet-ef` tool as a local tool in the demo, for creating migrations.
- The image is in public preview and only the `:latest` tag is published, so a new image can change test behavior without a code change.
- Pipeline runs use the free Microsoft-hosted agent minutes.
