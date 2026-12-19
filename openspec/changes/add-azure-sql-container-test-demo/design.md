# Design

## Context

See proposal.md for why. The closest existing demo is `azure-sql-database/passwordless`: a .NET 10 minimal API with a todo table, plain `Microsoft.Data.SqlClient` commands and a connection string read from `ConnectionStrings:Todos`. This demo keeps the API surface, the table and the connection string setting, but uses EF Core, which is how most .NET apps reach Azure SQL Database, and targets .NET 11. The differences: the tests run against the Azure SQL Database container (`mcr.microsoft.com/mssql/azure-sql-db-server:latest`), and the Azure deployment is smaller: one App Service, a Basic database and no Microsoft Entra groups.

Facts about the image that shape the design:
- It needs `ACCEPT_EULA=Y` and `MSSQL_SA_PASSWORD`, and listens on port 1433.
- It has no health check. The engine is ready some seconds after the container starts. `sqlcmd` is bundled at `/opt/mssql-tools18/bin/sqlcmd`.
- It creates no user database, and `USE` does not switch databases (Azure SQL Database behavior). A database has to be created from `master`, and clients connect to it with a new connection. EF Core's migrations do this when the database doesn't exist yet.
- Only the `:latest` tag is published, for `linux/amd64` and `linux/arm64`.

## Goals / Non-Goals

**Goals:**
- One command, `dotnet test`, runs the four tests on a laptop, with no other setup than a running container runtime.
- Readers can read all of the code in one sitting: one API project with one `DbContext` and one migration, and one test project.
- The same `dotnet test` runs unchanged in an Azure DevOps pipeline. The pipeline adds no test code, settings or secrets of its own.
- `azd up` deploys the same API, with the same migrations, to App Service and Azure SQL Database, so readers see what the container stood in for. `azd down --purge` removes all of it.

**Non-Goals:**
- Caching the image between pipeline runs. Each run on a fresh hosted agent pulls it again.
- Running the API on its own on a laptop. No compose file or launch profile is part of the demo.
- Running the tests against the Azure database. The tests only ever use the container.
- Test isolation beyond "each test creates its own todo". No cleanup, transactions or database reset between tests.

## Decisions

### Layout
```
Azure Repos: benjaminbork / Demos / azure-sql-container-integration-tests
(locally at azure-sql-database/container-integration-tests in the demos clone;
 published as a copy to the same folder of the GitHub demos repository)
  ContainerIntegrationTests.slnx
  README.md
  azure.yaml                azd: one service (Todos.Api on App Service), postprovision hook
  azure-pipelines.yml       Azure DevOps: dotnet test only
  infra/                    Bicep (main, resources), hooks/postprovision.ps1 + .sh, sql/users.sql
  dotnet-tools.json         dotnet-ef as a local tool
  src/Todos.Api/            minimal API, TodoDbContext, Todo endpoints, Migrations/
  tests/Todos.Api.Tests/    WebApplicationFactory + four tests
```
A solution file lets `dotnet test` run from the demo folder. `azd up` also runs from the demo folder.

### Repository
The pipeline works against a private Azure Repos Git repository, `azure-sql-container-integration-tests` in the project `Demos` of the personal organization `benjaminbork`, with the demo folder's contents at its root. This is the architecture the post shows. Locally the folder stays at `azure-sql-database/container-integration-tests` in the `demos` clone, with its own `.git` whose `origin` is Azure Repos; the `demos` clone lists the folder in `.git/info/exclude`, so `git status` there doesn't show it. The demo's own `.gitignore` keeps `bin/`, `obj/`, `TestResults/` and `.azure/` out.

For readers, Benjamin publishes the same files to `azure-sql-database/container-integration-tests` in the public GitHub `demos` repository when the post goes live, and the post links there. A nested `.git` can't be committed as files, so the copy leaves `.git` out.
- Alternative: GitHub as the only copy, with the pipeline reading from GitHub through a service connection. Rejected because the post shows a pipeline that works against Azure Repos.
- Alternative: Azure Repos only, with no GitHub copy. Rejected because readers couldn't open the code.
- Alternative: a public Azure DevOps project, so readers can also open the runs. Rejected; the project stays private and the post shows a run's Tests tab as a screenshot.
- Trade-off: two copies. Azure Repos is the source; the GitHub copy is refreshed by hand when the demo changes.

### .NET 11
Both projects target `net11.0`, with EF Core, `Microsoft.AspNetCore.Mvc.Testing` and `dotnet-ef` on 11.0.x. App Service runs it on the Linux runtime that `az webapp list-runtimes --os-type linux` lists as `dotnet:11`; in Bicep that is `linuxFxVersion: 'DOTNET|11'` (the catalog uses a colon, `linuxFxVersion` a pipe). Note that the stack name changed: .NET 10 was `DOTNETCORE|10.0`.
- Alternative: stay on .NET 10, the repo's default and an LTS release. Rejected because the post should show the current release; the proposal lists it as an exception.

### EF Core with UseAzureSql
`TodoDbContext` has one `DbSet<Todo>` and maps `Todo` to `dbo.Todos` with the same columns as the passwordless demo (`Id uniqueidentifier`, `Title nvarchar(200)`, `IsComplete bit`, `CreatedAt datetimeoffset` with a database default). `Program.cs` registers it with `AddDbContext` and `UseAzureSql(connectionString)`, EF Core's provider configuration for Azure SQL Database. The endpoints use the context directly; there is no repository layer. One migration, `InitialCreate`, creates the table.
- Creating migrations: `dotnet ef migrations add` builds the app, and `Program.cs` throws when `ConnectionStrings:Todos` is missing. A small `IDesignTimeDbContextFactory<TodoDbContext>` with a placeholder connection string lets the tool create migrations without a database; it never connects.
- Alternative: plain `Microsoft.Data.SqlClient` with parameterized commands, like the passwordless demo (the first version of this demo). Replaced because most readers' apps use EF Core, and "the same migrations ran against the Azure SQL engine" is closer to their work than a hand-written script.

### Migrations at startup, in the tests and in Azure
`Program.cs` calls `Database.Migrate()` on a scoped `TodoDbContext` before `app.Run()`. In the tests, the API starts inside `WebApplicationFactory` against the container, finds no `todos` database, creates it from `master` and applies `InitialCreate`. In Azure, the API starts in App Service, finds the database Bicep created, and applies `InitialCreate` on its first start; later starts find nothing to apply. The same startup code runs in both places, which is the post's message: what the tests ran is what Azure runs. EF Core locks the migrations history while it migrates, so two instances starting at once don't apply a migration twice.
- Alternative: the postprovision hook runs an idempotent script from `dotnet ef migrations script --idempotent` with go-sqlcmd. Rejected by choice for this post: it keeps the app's rights at read and write, but adds a tool and a step to the deployment, and the tests would still migrate differently from Azure.
- Alternative: a hand-written `schema.sql` run by the tests and by the hook (an earlier version of this design). Replaced together with plain SqlClient.
- Trade-off: the app's database user needs `db_ddladmin`. Accepted for a demo; the blog post names a separate migration step with its own identity for production.

### Testcontainers with the MsSql module and a custom image
The fixture uses `Testcontainers.MsSql`'s `MsSqlBuilder` with `.WithImage("mcr.microsoft.com/mssql/azure-sql-db-server:latest")` and `.WithPassword(...)` set to a random strong password generated per run. The module already sets `ACCEPT_EULA`, maps the port and waits by running `sqlcmd` inside the container. The spike (task 1.1) confirmed the module works with this image unchanged: the wait strategy finds the bundled `sqlcmd`, the container is ready in about 20 seconds, and `SERVERPROPERTY('EngineEdition')` returns 5.
- Alternative: a generic `ContainerBuilder` with an explicit wait strategy. Not needed, as the spike showed.
- Alternative: start the container by hand with `docker run` before `dotnet test`. Rejected because readers would need a second step and a container to clean up.

### One container for all four tests
The test project follows the pattern from Milan Jovanović's [Testcontainers best practices](https://www.milanjovanovic.tech/blog/testcontainers-best-practices-dotnet-integration-testing), so readers who know it recognise the code. `IntegrationTestWebAppFactory` inherits `WebApplicationFactory<Program>` and implements xUnit's `IAsyncLifetime`. It holds the container as a field. `InitializeAsync` starts the container and builds the connection string for the database `todos`; the API's startup migration creates that database and its table when the first test creates a client. `ConfigureWebHost` sets `ConnectionStrings:Todos` with `UseSetting`, so the API's own DI registrations stay untouched. `DisposeAsync` disposes the host, then removes the container. The test class takes the factory through `IClassFixture` and creates its `HttpClient` from it. All four tests share one container.
- Alternative: a separate fixture class that holds both the container and a `WebApplicationFactory` (the first version of this demo). Replaced because the factory pattern is one class less and is what readers find in the posts they already know.
- Alternative: `ICollectionFixture` with a shared base class, as the same post recommends for many test classes. Not needed for one test class.
- Alternative: one container per test. Rejected because each start costs several seconds and adds nothing to the message.

### API surface
| Method | Route | Success | Not found |
|---|---|---|---|
| POST | `/todos` | 201 with `Location` and the todo | - |
| GET | `/todos/{id}` | 200 with the todo | 404 |
| PUT | `/todos/{id}` | 204 | 404 |
| DELETE | `/todos/{id}` | 204 | 404 |

PUT takes `{ "title": "...", "isComplete": true }`. There is no list endpoint, because no test needs one.

### Connection strings: container and Azure
The API reads `ConnectionStrings:Todos` only from configuration and has no default value in `appsettings.json`, so no password is ever in the repo. Two places set it:
- **Tests**: the factory sets the container's connection string, SQL authentication with `sa` and `TrustServerCertificate=True`, because the container has a self-signed certificate.
- **Azure**: Bicep sets an App Service connection string `Server=tcp:<server>.database.windows.net,1433;Database=todos;Authentication=Active Directory Default;Encrypt=True`. In App Service, `Active Directory Default` signs in with the app's system-assigned managed identity. The API references `Microsoft.Data.SqlClient.Extensions.Azure` for this, as in the passwordless demo.

### Azure resources
`azd up` provisions one resource group:
- **App Service plan F1 (Free) and one Linux App Service** for .NET 11, with a system-assigned managed identity. F1 needs no VM quota; the app sleeps when idle, which is fine for a demo.
- **Azure SQL logical server** with Microsoft Entra authentication only (no SQL logins). The Entra admin is the person who runs `azd up` (their principal id from azd), not a group. Public network access with the "Allow Azure services" firewall rule, so App Service can reach it; the README calls this a demo shortcut and points to private endpoints for production.
- **Database `todos` on Basic (5 DTU)**, the cheapest DTU tier.
- Alternative: serverless with the free offer, as in the passwordless demo. Rejected because the post uses the cheapest DTU tier, and readers compare a fixed monthly price more easily.
- Alternative: Microsoft Entra groups for admins, developers and the app, as in the passwordless demo. Rejected because roles are the passwordless post's topic, not this one's.

### Database setup in a postprovision hook
Bicep can't create database users, so `azd` runs `infra/hooks/postprovision.ps1` (Windows) or `.sh` (macOS, Linux) after provisioning, signed in as the deployer. It finds go-sqlcmd, adds a firewall rule for the deployer's IP, then runs `infra/sql/users.sql` with `--authentication-method ActiveDirectoryDefault`. `users.sql` creates the App Service's user with `CREATE USER [<app name>] FROM EXTERNAL PROVIDER` and adds it to `db_datareader`, `db_datawriter` and `db_ddladmin` (for the startup migration); it checks first, so it is safe to run again. `azd up` provisions, then runs the hook, then deploys the app, so the user exists before the app's first start. The hook retries while the firewall rule and the admin assignment take effect. The structure follows the passwordless demo's hook.

### Azure DevOps pipeline
`azure-pipelines.yml` sits at the repository root, next to the solution. The pipeline reads it from Azure Repos in the same project, so it needs no service connection. In the GitHub copy the file is only there to read.

```
Azure DevOps project Demos (private, benjaminbork)
  Azure Repos: azure-sql-container-integration-tests
    azure-pipelines.yml  <---- read by ----   pipeline
                                                |
                                                v
                                   Microsoft-hosted ubuntu-latest agent
                                     1. UseDotNet@2      .NET 11 SDK
                                     2. dotnet test      Testcontainers -> container on the agent
                                     3. PublishTestResults@2   TRX -> Tests tab (also when tests fail)
```

- **Triggers**: a CI trigger on `main`, with no path filter because the repository holds only this demo. Azure Repos ignores the YAML `pr:` block, so pull requests into `main` are checked by a build validation branch policy that runs this pipeline. The YAML has no `pr:` block.
- **Agent**: `ubuntu-latest`. It has Docker running Linux containers, so Testcontainers finds the runtime with no extra step, and it has enough CPU and memory for the container.
- **SDK**: `UseDotNet@2` with version `11.x`. `global.json` only sets the test runner, not an SDK version, so the pipeline names the version itself.
- **Working directory**: `dotnet test` runs in the repository root, which is the demo folder, so the same command as on a laptop.
- **Test results**: the tests write a TRX file and `PublishTestResults@2` publishes it with `condition: succeededOrFailed()`, so a failing run still shows which test failed. xUnit v3 on Microsoft.Testing.Platform may write TRX with a built-in report option; if it can't, the test project gets `Microsoft.Testing.Extensions.TrxReport`.
- **No secrets**: the `sa` password is still generated in the fixture. The YAML references no variable group, no secret variable and no Azure service connection.
- Alternative: GitHub Actions. Rejected because the post shows Azure DevOps.
- **No deployment**: `azd up` from the reader's machine deploys the app; the pipeline only tests.
- Alternative: a deploy stage after the tests. Rejected for now because it needs an Azure service connection and SQL rights for the pipeline's identity, which would make the pipeline a topic of its own.
- Alternative: start the container as a pipeline service container. Rejected because the pipeline would then differ from the laptop run, and the fixture already starts and removes the container.

## Risks / Trade-offs

- [.NET 11 is a Standard Term Support release, and the repo's other demos use .NET 10 (LTS)] -> The proposal names it as an exception. Moving the demo to the next LTS is a small change: target framework, package versions and the App Service runtime.
- [EF Core 11 may not work with the pinned `Microsoft.Data.SqlClient` 8.0.0] -> The build and tests show it; if they don't work together, stop and ask before changing the SqlClient version.
- [The App Service runtime string `DOTNET|11` comes from the CLI catalog, not from a deployment] -> `azd up` on .NET 11 verifies it before the pipeline work starts.

- [The image is in preview and only `:latest` exists, so a new image can break the tests without a code change] -> The blog post says so.
- [The first run pulls a ~600 MB image] -> The blog post names it.
- [Windows readers with Docker Desktop set to Windows containers] -> The blog post states Linux containers are required.
- [An Azure DevOps organization without a Microsoft-hosted parallel job can't run the pipeline until the free grant is requested, and approval can take a few days] -> The first run shows whether `benjaminbork` has one; if not, Benjamin requests it. The blog post names the request as a setup step.
- [The Azure DevOps project is private, so readers can't open the repository or the pipeline runs] -> The code is copied to GitHub, and the post shows a screenshot of a run's Tests tab.
- [The build validation policy makes `main` accept changes only through pull requests] -> Accepted; it is what the post shows. Benjamin can grant himself "Bypass policies when pushing" if he needs a direct push.
- [The GitHub copy can drift from Azure Repos] -> Azure Repos is the source; Benjamin copies the files again when the demo changes.
- [`git add` of a folder with its own `.git` commits only a pointer, not the files] -> The copy to GitHub leaves `.git` out.
- [Every pipeline run pulls the ~600 MB image on a fresh agent] -> Accepted; it adds about a minute to a run, and caching would add steps readers have to understand.
- [The Basic database costs about 5 USD a month until it is removed] -> The README shows `azd down --purge` next to `azd up`.
- [The hook needs go-sqlcmd and the deployer's public IP in the firewall] -> The hook stops with an install hint when go-sqlcmd is missing, and the IP rule stays until `azd down --purge` removes the server.
- ["Allow Azure services" lets any Azure-hosted client reach the server's sign-in] -> Entra-only authentication still blocks everyone without a database user; the blog post names private endpoints for production.
- [The App Service's identity can change the schema (`db_ddladmin`)] -> Accepted for the demo; the blog post names a separate migration step with its own identity for production.
- [A failed migration stops the app from starting] -> Accepted; the App Service log shows the EF Core error, and the blog post says where to look.
- [EF Core 10's SQL Server provider was built against an older `Microsoft.Data.SqlClient` than the 8.0 the demo pins] -> The build and the tests show whether they work together; if not, the versions are aligned before deploying.
- [The four tests share one database] -> Each test creates its own todo and asserts only on that todo, so order doesn't matter.

## Open Questions

- The exact folder and project names can change during implementation without affecting the specs.
