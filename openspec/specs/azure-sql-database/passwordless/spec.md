# azure-sql-database/passwordless Specification

## Purpose
A deployable demo that shows Azure SQL Database used without any passwords: admins, developers and apps all sign in with Microsoft Entra ID, and each gets only the database permissions it needs.

## Requirements

### Requirement: One-command deploy and clean-up
The demo SHALL deploy every Azure resource, Entra group and database object it needs with `azd up` from its own folder, and SHALL remove the Azure resources with `azd down --purge`.

#### Scenario: Fresh deploy
- **WHEN** a reader clones the repository, signs in with `azd auth login` and `az login`, and runs `azd up` in `azure-sql-database/passwordless`
- **THEN** the deployment finishes without manual steps and prints the URLs of App Service A, B and C

#### Scenario: Clean-up
- **WHEN** the reader runs `azd down --purge`
- **THEN** the resource group and everything in it is deleted

### Requirement: SQL logins are disabled
The logical server SHALL allow only Microsoft Entra authentication. SQL authentication (logins with a user name and password) MUST be disabled.

#### Scenario: SQL login is rejected
- **WHEN** anyone tries to connect with SQL authentication
- **THEN** the server rejects the login

#### Scenario: Server setting
- **WHEN** a reader opens the logical server in the Azure portal
- **THEN** Microsoft Entra-only authentication shows as enabled

### Requirement: No secrets in the demo
The demo MUST NOT contain or create passwords, keys or connection strings with credentials, in code, configuration, app settings or deployment outputs.

#### Scenario: App settings have no credentials
- **WHEN** a reader inspects the App Service app settings and connection strings
- **THEN** they contain the server and database name but no password, key or secret

### Requirement: Admins group is the server admin
A Microsoft Entra security group for admins SHALL be the Microsoft Entra admin of the logical server, and the person who runs `azd up` SHALL be a member of it.

#### Scenario: Deploying user can administer the database
- **WHEN** the deploying user connects with their Entra account after `azd up`
- **THEN** they are signed in as a member of the admin group and can create users and tables

### Requirement: Devs group gets developer access
A Microsoft Entra security group for developers SHALL exist as a database user that can read, write and change the schema, and MUST NOT be a server admin.

#### Scenario: Developer reads and writes
- **WHEN** a member of the Devs group connects with their Entra account
- **THEN** they can read and change rows in the todo table and create or alter tables

#### Scenario: Developer cannot manage users
- **WHEN** a member of the Devs group tries to create a database user
- **THEN** the database denies it

### Requirement: Apps share permissions through a group
App Service A and App Service B SHALL each have their own managed identity, both identities SHALL be members of an App group, and that group SHALL be a database user with read and write access to the data.

#### Scenario: App A and B read and write
- **WHEN** a client calls `GET /todos` or `POST /todos` on App Service A or App Service B
- **THEN** the request succeeds, reading or adding todos in the database

### Requirement: App with fewer permissions gets its own user
App Service C SHALL have its own managed identity and its own database user with read-only access, independent of the App group.

#### Scenario: App C reads
- **WHEN** a client calls `GET /todos` on App Service C
- **THEN** the request succeeds and returns the todos

#### Scenario: App C cannot write
- **WHEN** a client calls `POST /todos` on App Service C
- **THEN** the API responds with 403 and a problem details body saying the database denied the write

### Requirement: Apps show who they are
Each App Service SHALL expose an endpoint that returns the database login and user it is connected as and its database role memberships.

#### Scenario: App reports its identity
- **WHEN** a client calls `GET /whoami` on any of the three App Services
- **THEN** the response shows the app's identity as seen by the database and the roles it holds through its group or its own user

### Requirement: Same code runs locally
The API SHALL connect with the same configuration locally as in Azure, using the developer's own Entra sign-in instead of a managed identity.

#### Scenario: Local run as a developer
- **WHEN** a member of the Admins or Devs group runs the API locally after `az login`
- **THEN** it connects to the database with their Entra identity and serves `/todos` without any password configured
