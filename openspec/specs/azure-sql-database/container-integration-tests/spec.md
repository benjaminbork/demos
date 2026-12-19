# azure-sql-database/container-integration-tests Specification

## Purpose
A demo that shows the Azure SQL Database container in its main job: integration tests for a small todo API that run against the Azure SQL Database engine on a laptop and in an Azure DevOps pipeline, without a database in Azure, and the same API deployed to App Service with a real Azure SQL Database.

## Requirements

### Requirement: Tests run with one command
The demo SHALL run all of its integration tests with `dotnet test` from its own folder. The only prerequisites SHALL be the .NET 11 SDK and a running container runtime for Linux containers.

#### Scenario: Fresh clone
- **WHEN** someone clones the demo's Azure Repos repository and runs `dotnet test` in its root, or runs it in `azure-sql-database/container-integration-tests` of the GitHub copy
- **THEN** the Azure SQL Database container starts, all four tests pass, and the container is removed when the run ends

#### Scenario: No container runtime
- **WHEN** a reader runs `dotnet test` without a running container runtime
- **THEN** the run fails with an error that names the missing container runtime

### Requirement: Tests run in an Azure DevOps pipeline
The demo SHALL include an Azure DevOps pipeline definition at the root of its Azure Repos repository that runs the same `dotnet test` on a Microsoft-hosted Linux agent. The pipeline SHALL run for pushes to `main` and as a check on pull requests into `main`, SHALL publish the test results to the run, and MUST NOT need a secret, a variable group or a service connection.

#### Scenario: Push to main
- **WHEN** a commit reaches `main` of the demo's Azure Repos repository
- **THEN** the pipeline runs, the Azure SQL Database container starts on the agent, all four tests pass, and the run's Tests tab lists the four passed tests

#### Scenario: Pull request
- **WHEN** a pull request into `main` is created or updated
- **THEN** the pipeline runs as a required check on that pull request

#### Scenario: Failing test
- **WHEN** a test fails in a pipeline run
- **THEN** the run fails and its Tests tab names the failed test

#### Scenario: No secrets in the pipeline
- **WHEN** a reader reads the pipeline definition and the pipeline's settings in Azure DevOps
- **THEN** they find no secret, no variable group and no service connection

### Requirement: Deploys to Azure with azd
The demo SHALL deploy the API to an App Service and an Azure SQL Database with `azd up` from its own folder, run on the reader's machine. After `azd up`, the API in App Service SHALL create, read, update and delete todos in the Azure SQL Database without further manual steps. The database SHALL use the Basic (5 DTU) tier.

#### Scenario: Fresh deployment
- **WHEN** a reader signed in to Azure runs `azd up` in `azure-sql-database/container-integration-tests`
- **THEN** the App Service and the database are created, the table exists, and a `POST /todos` followed by `GET /todos/{id}` against the App Service URL returns the created todo

#### Scenario: Deploy again
- **WHEN** the reader runs `azd up` a second time on the same environment
- **THEN** it succeeds and the todos created before are still there

### Requirement: Removes from Azure with azd
`azd down --purge` SHALL remove every Azure resource the demo created, so that nothing keeps costing money.

#### Scenario: Clean up
- **WHEN** the reader runs `azd down --purge`
- **THEN** the resource group and everything in it are gone, and nothing that costs money is left behind. App Service keeps a free restore point of the deleted app for 30 days, which is expected

### Requirement: No secrets in Azure
In Azure, the API MUST sign in to the database with the App Service's managed identity. The database server MUST allow Microsoft Entra authentication only, and no password or connection string with credentials SHALL exist in the App Service settings, the Bicep files or the azd environment.

#### Scenario: App settings have no password
- **WHEN** a reader looks at the App Service's connection strings and app settings
- **THEN** the database connection string names no user and no password

#### Scenario: SQL logins are refused
- **WHEN** someone tries to sign in to the Azure database with a SQL login
- **THEN** the server refuses it because only Microsoft Entra authentication is allowed

### Requirement: Migrations at startup, in the tests and in Azure
The API SHALL create and update its schema by applying its migrations when it starts, with the same code in the tests and in Azure. The demo SHALL NOT need a separate schema step, neither in the tests nor in the deployment.

#### Scenario: Tests start with an empty container
- **WHEN** the tests start the API against a new container that has no `todos` database
- **THEN** the API's startup creates the database and the table, and the tests pass

#### Scenario: First start in Azure
- **WHEN** the API starts in App Service for the first time after `azd up`
- **THEN** its startup creates the table in the Azure database, and the API serves todos without any manual step

#### Scenario: Later start in Azure
- **WHEN** the API restarts in App Service with no new migration
- **THEN** it starts without changing the schema, and the stored todos are still there

#### Scenario: Same table in both places
- **WHEN** a reader compares the migrations history in the test container with the one in the Azure database
- **THEN** both list the same migrations

### Requirement: Tests use the Azure SQL Database engine
The tests SHALL run against the image `mcr.microsoft.com/mssql/azure-sql-db-server`, not the SQL Server image and not a database in Azure.

#### Scenario: Engine edition
- **WHEN** a reader connects to the container the tests started and queries `SERVERPROPERTY('EngineEdition')`
- **THEN** it returns 5 (Azure SQL Database)

### Requirement: No stored credentials
The demo MUST NOT store a password or a connection string with credentials in code or configuration files. The container's `sa` password SHALL be generated at random for each test run.

#### Scenario: Repository has no password
- **WHEN** a reader searches the demo folder for a password or a connection string with credentials
- **THEN** none is found

#### Scenario: Password changes per run
- **WHEN** the tests run twice
- **THEN** each run's container uses a different `sa` password

### Requirement: Create a todo
The API SHALL create a todo from a title with `POST /todos` and return 201 with the new todo (id, title, `isComplete` false, creation time) and a `Location` header pointing to it.

#### Scenario: Create test
- **WHEN** the create test posts a todo with a title
- **THEN** the response is 201, the body has a new id and the posted title with `isComplete` false, and `Location` is `/todos/{id}`

### Requirement: Read a todo
The API SHALL return one todo with `GET /todos/{id}`, or 404 when no todo has that id.

#### Scenario: Read test
- **WHEN** the read test creates a todo and then gets `/todos/{id}`
- **THEN** the response is 200 and the body matches the created todo

#### Scenario: Unknown id
- **WHEN** a client gets `/todos/{id}` for an id that does not exist
- **THEN** the response is 404

### Requirement: Update a todo
The API SHALL replace a todo's title and `isComplete` with `PUT /todos/{id}` and return 204, or 404 when no todo has that id.

#### Scenario: Update test
- **WHEN** the update test creates a todo, puts a new title with `isComplete` true, and then gets `/todos/{id}`
- **THEN** the put returns 204 and the get returns the new title with `isComplete` true

#### Scenario: Update unknown id
- **WHEN** a client puts to `/todos/{id}` for an id that does not exist
- **THEN** the response is 404

### Requirement: Delete a todo
The API SHALL delete a todo with `DELETE /todos/{id}` and return 204, or 404 when no todo has that id.

#### Scenario: Delete test
- **WHEN** the delete test creates a todo, deletes it, and then gets `/todos/{id}`
- **THEN** the delete returns 204 and the get returns 404

#### Scenario: Delete unknown id
- **WHEN** a client deletes `/todos/{id}` for an id that does not exist
- **THEN** the response is 404

### Requirement: Tests are independent
Each of the four tests SHALL create the todo it works with and assert only on that todo, so the tests pass in any order and when run alone.

#### Scenario: Run one test alone
- **WHEN** a reader runs only the update test with `dotnet test --filter-method`
- **THEN** it passes
