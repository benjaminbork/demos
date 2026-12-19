# Tasks

## 1. Spike: Testcontainers with the Azure SQL Database image

- [x] 1.1 In a scratch test, start `mcr.microsoft.com/mssql/azure-sql-db-server:latest` with `MsSqlBuilder`, `.WithImage(...)` and a random password, then run `SELECT SERVERPROPERTY('EngineEdition')`. Verify it returns 5 and note the start time. If the module's wait strategy or defaults fail, switch the design to a generic `ContainerBuilder` with a `sqlcmd` wait strategy and record the decision in design.md

## 2. Scaffold

- [x] 2.1 Create `azure-sql-database/container-integration-tests/` with `ContainerIntegrationTests.slnx`, `src/Todos.Api` (.NET 10 minimal API) and `tests/Todos.Api.Tests` (xUnit, references the API, `Testcontainers.MsSql`, `Microsoft.AspNetCore.Mvc.Testing`). Verify `dotnet build` succeeds from the demo folder
- [x] 2.2 Add a `.gitignore` for `bin/`, `obj/` and test results. Verify `git status` shows no build output after a build

## 3. Todo API

- [x] 3.1 Add `schema.sql` with the `dbo.Todos` table from the design. Verify it runs without errors against the spike's container on a new database
- [x] 3.2 Implement `POST /todos`, `GET /todos/{id}`, `PUT /todos/{id}` and `DELETE /todos/{id}` with `Microsoft.Data.SqlClient` and parameterized commands, reading only `ConnectionStrings:Todos` and failing at startup when it's missing. Verify `dotnet build` succeeds and `appsettings*.json` contain no connection string

## 4. Integration tests

- [x] 4.1 Write the shared fixture: start the container with a random `sa` password, create database `todos` on `master`, apply `schema.sql` on a new connection to `todos`, and build a `WebApplicationFactory<Program>` with `ConnectionStrings:Todos` pointing to it. Verify the fixture starts and disposes the container (no container left in `docker ps -a` after the run)
- [x] 4.2 Write the create test (201, new id, posted title, `isComplete` false, `Location` header). Verify it passes
- [x] 4.3 Write the read test (create, then GET returns the same todo). Verify it passes
- [x] 4.4 Write the update test (create, PUT new title with `isComplete` true returns 204, GET returns the new values). Verify it passes
- [x] 4.5 Write the delete test (create, DELETE returns 204, GET returns 404). Verify it passes
- [x] 4.6 Verify the spec's independence and runtime scenarios: run each test alone with `dotnet test --filter-method` and see it pass; run `dotnet test` with the container runtime stopped and see an error that names the missing runtime

## 5. End-to-end check

- [x] 5.1 From a fresh clone, run `dotnet test` in the demo folder and verify all four tests pass
- [x] 5.2 Verify no stored credentials: search the demo folder for `Password`, `sa` and `User ID`, and check that only the fixture's generated password and the code that passes it to the container match

## 6. Documentation

- [x] 6.1 Write `azure-sql-database/container-integration-tests/README.md`: blog post link (placeholder until the post is published), one-paragraph summary, prerequisites (.NET 10 SDK, a container runtime set to Linux containers with 2 CPUs and 4 GB of memory), Run (`dotnet test`), and the preview caveats (`:latest` only, image pull time). Verify every command in it was run in groups 4 and 5
- [x] 6.2 ~~Add the demo row to the table in the root `README.md` (Azure SQL Database · Integration tests with the Azure SQL Database container · blog post · .NET 10 · Testcontainers) and verify the links resolve~~ (superseded by 11.4: the demo is not in the GitHub repository, so the row is removed)

## 7. WebApplicationFactory pattern

- [x] 7.1 Replace `TodoApiFixture` with `IntegrationTestWebAppFactory : WebApplicationFactory<Program>, IAsyncLifetime`: the container as a field, `InitializeAsync` starts it, creates `todos` and applies `schema.sql`, `ConfigureWebHost` sets `ConnectionStrings:Todos` with `UseSetting`, `DisposeAsync` disposes the host and then the container. Verify `dotnet build` succeeds
- [x] 7.2 Change `TodoApiTests` to take the factory through `IClassFixture` and create its `HttpClient` with `CreateClient()`. Verify all four tests pass, each test passes alone with `--filter-method`, and no container from the run is left in `docker ps -a`

## 8. Azure deployment

- [x] 8.1 Make `schema.sql` safe to run again with `IF OBJECT_ID(N'dbo.Todos', N'U') IS NULL`. Verify `dotnet test` still passes and running the script twice against the test container gives no error (superseded by 8.7: `schema.sql` is removed when EF Core migrations take over)
- [x] 8.2 Add `Microsoft.Data.SqlClient.Extensions.Azure` to the API. Verify `dotnet build` succeeds and `dotnet test` still passes
- [x] 8.3 Add `azure.yaml` and Bicep in `infra/`: App Service plan F1, Linux App Service for .NET 10 with a system-assigned managed identity and the `Active Directory Default` connection string, an Entra-only SQL server with the deployer as Entra admin and the "Allow Azure services" rule, and a Basic `todos` database. Verify `az bicep build` succeeds and the files contain no password or SQL login
- [x] 8.4 Add `infra/sql/users.sql` and the postprovision hooks (`.ps1`, `.sh`): find go-sqlcmd, add the deployer's IP to the firewall, run `schema.sql` and `users.sql` with Entra sign-in, retry while permissions take effect. Verify both scripts can run twice without error
- [x] 8.5 Add `Microsoft.EntityFrameworkCore.SqlServer` and `Microsoft.EntityFrameworkCore.Design` (10.0.x) to the API and `dotnet-ef` as a local tool (`dotnet-tools.json`) in the demo folder. Verify `dotnet build` succeeds with `Microsoft.Data.SqlClient` 8.0.0 still pinned, with no downgrade or version conflict warnings; if EF Core and SqlClient 8 don't work together, stop and ask before changing versions
- [x] 8.6 Replace `Db.cs` with `TodoDbContext` (one `DbSet<Todo>`, mapped to `dbo.Todos` with the same columns and the `SYSDATETIMEOFFSET()` default for `CreatedAt`), register it with `UseAzureSql`, rewrite the four endpoints with EF Core, and add an `IDesignTimeDbContextFactory<TodoDbContext>` with a placeholder connection string. Verify `dotnet build` succeeds and the routes and status codes match the design's API table
- [x] 8.7 Create the `InitialCreate` migration with `dotnet ef migrations add`, call `Database.Migrate()` at startup, and remove `schema.sql` and its link from the test project. Verify the migration creates `dbo.Todos` with the same columns as before
- [x] 8.8 Simplify `IntegrationTestWebAppFactory`: start the container and set the connection string to `todos`, without `CREATE DATABASE` or a schema script. Verify all four tests pass, each passes alone, and the container's `__EFMigrationsHistory` lists `InitialCreate`. If EF Core can't create the database in the container, keep `CREATE DATABASE` in the factory and record it in design.md
- [x] 8.9 Change the postprovision hooks to run only `users.sql`, and add `db_ddladmin` to the app's user in `users.sql`. Verify `users.sql` runs twice without error in a container user database, the user ends up in `db_datareader`, `db_datawriter` and `db_ddladmin`, and both hook scripts pass a syntax check
- [x] 8.10 Run `azd up` from the demo folder. Verify the App Service answers `POST /todos` and `GET /todos/{id}` with a todo stored in the Azure database, the table was created by the app's first start (`__EFMigrationsHistory` lists `InitialCreate`), and the App Service settings name no user or password
- [x] 8.11 Run `azd up` again on the same environment, then restart the App Service. Verify both succeed, no new migration is applied, and the todo from 8.10 is still there
- [x] 8.12 Try a SQL login against the Azure server and verify it is refused, then run `azd down --purge` and verify the resource group is gone

## 9. Move to .NET 11

- [x] 9.1 Retarget `Todos.Api` and `Todos.Api.Tests` to `net11.0`, and move `Microsoft.EntityFrameworkCore.SqlServer`, `Microsoft.EntityFrameworkCore.Design`, `Microsoft.AspNetCore.Mvc.Testing` and the `dotnet-ef` local tool to 11.0.x. Run `dotnet list package --vulnerable --include-transitive` and drop the `Microsoft.Bcl.Cryptography` pin if it is no longer needed. Verify `dotnet build` has no warnings, `dotnet test` passes all four tests, the README's single-test command passes, and `dotnet ef migrations has-pending-model-changes` reports none
- [x] 9.2 Change the App Service runtime in Bicep to `DOTNET|11`. Verify `az bicep build` reports no errors or warnings
- [x] 9.3 Run `azd up`, verify the App Service runs .NET 11 and answers `POST /todos` and `GET /todos/{id}`, then run `azd down --purge` and verify the resource group is gone
- [x] 9.4 Change the demo README's summary and prerequisites to .NET 11 and the .NET 11 SDK. Verify no `.NET 10` mention is left in the demo folder except where it describes the passwordless demo

## 10. Azure DevOps pipeline

- [x] 10.1 Make the tests write a TRX file: try xUnit v3's built-in report option first, add `Microsoft.Testing.Extensions.TrxReport` only if it can't. Verify a local `dotnet test` with the option writes a `.trx` file and all four tests still pass
- [x] 10.2 Add `azure-pipelines.yml` to the demo folder (the repository root): CI trigger on `main` with no path filter and no `pr:` block; `ubuntu-latest`; `UseDotNet@2` with `11.x`; `dotnet test`; `PublishTestResults@2` for the TRX with `condition: succeededOrFailed()`. Verify the YAML references no variable group, secret variable or service connection
- [x] 10.3 (Claude, with the `az devops` CLI) Create the private project `Demos` in `benjaminbork` and the Git repository `azure-sql-container-integration-tests`. Add the demo folder to the `demos` clone's `.git/info/exclude`, run `git init` in the demo folder, commit with the demo's `.gitignore` in place, and push `main` to Azure Repos. Create the pipeline from `azure-pipelines.yml`. Verify `git status` in the `demos` clone no longer lists the folder, the pushed tree has no `bin/`, `obj/`, `TestResults/` or `.azure/`, and the pipeline shows up. If the organization has no Microsoft-hosted parallel job, Benjamin requests the free grant
- [x] 10.4 Run the pipeline on `main` and verify the run passes and its Tests tab lists the four passed tests
- [x] 10.5 Add a build validation policy on `main` that runs the pipeline. Verify a pull request into `main` runs the pipeline as a required check
- [x] 10.6 Verify the failing case: on a branch, make one assertion fail, run the pipeline, and see the run fail with that test named in the Tests tab. Drop the branch afterwards

## 11. Documentation

- [x] 11.1 In the demo README, point "What to look at" to `IntegrationTestWebAppFactory.cs` and link the Milan Jovanović post the pattern comes from. Verify every file named there exists
- [x] 11.2 Add a "Run in Azure DevOps" section to the demo README: what the pipeline does, the setup steps from 10.3 (including the free agent request), and that it needs no secrets. Verify every step in it was done in 10.3 to 10.5
- [x] 11.3 Trim the demo README to the blog post link, the solution overview image (`solution-overview.svg`, the pipeline diagram from the blog post) and a "Deploy to Azure" section with the prerequisites, `azd up` (what it creates and the Basic database's cost in one line) and `azd down --purge`. The sections from 11.1 and 11.2, the run instructions and the caveats move to the blog post. Verify the image and every link resolve and both commands were run in group 8. Originally planned as: add a "Deploy to Azure" section to the demo README: what `azd up` creates, the prerequisites (Azure Developer CLI, Azure CLI signed in, go-sqlcmd), the cost of the Basic database, that the app creates its table on first start (and why its identity has `db_ddladmin`, with a separate migration step named for production), a request to try against the App Service URL, and `azd down --purge` at the end. Change the summary so it no longer says the demo has no database in Azure. Verify every command in it was run in group 8
- [x] 11.4 Remove this demo's row from the root `README.md` demo table of the GitHub repository. Verify `git status` in the `demos` clone shows no change to `README.md` and no file of the demo

## 12. Publish a copy on GitHub

- [x] 12.1 Point the blog post's GitHub link and snippet URLs to `azure-sql-database/container-integration-tests` in `benjaminbork/demos`, and add the demo's row back to the GitHub repository's root `README.md` (stack `Bicep · .NET 11 · EF Core · App Service · Testcontainers · Azure Pipelines`). Keep `azure-pipelines.yml`, the architecture image and its alt text on Azure Repos. Verify the pipeline snippet in the post matches `azure-pipelines.yml`
- [ ] 12.2 (Benjamin, when the post is published) Copy the demo's files without `.git` to `azure-sql-database/container-integration-tests` in the GitHub `demos` repository, commit them with the root `README.md` row, and push. Verify the GitHub links in the post resolve

## Workflow follow-up

- Archive the change with the OpenSpec archive workflow once the demo is built and checked, so `openspec/specs/azure-sql-database/container-integration-tests/spec.md` becomes the demo's living spec.
- Update the blog post link in both READMEs when the post is published.
