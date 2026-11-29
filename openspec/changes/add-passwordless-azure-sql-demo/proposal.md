# Proposal

## Why

The upcoming post "Go passwordless in Azure SQL Database" on benjaminbork.com needs a demo that readers can deploy with one `azd up` and see that nobody, not admins, not developers and not apps, signs in to Azure SQL Database with a password. The existing keyless Cosmos DB demo shows the same idea for Cosmos DB. Azure SQL adds two things worth showing: SQL logins that have to be switched off, and permissions that live inside the database as database users and roles.

## What Changes

- New demo folder `azure-sql-database/passwordless` that deploys with `azd up` and is removed with `azd down --purge`.
- A logical Azure SQL server with **Microsoft Entra-only authentication** (SQL logins disabled) and one Azure SQL Database.
- Three Microsoft Entra security groups, created in Bicep with the Microsoft Graph extension:
  - **Admins**: Microsoft Entra admin of the logical server. The person who runs `azd up` becomes a member.
  - **Devs**: a database user with read, write and schema-change roles.
  - **App group**: a database user with `db_datareader` and `db_datawriter`.
- Three App Services (A, B, C) on one App Service plan, each running the same small .NET 10 todo API and each with its own managed identity:
  - A and B are members of the App group, so they read and write through the group.
  - C gets its own database user with read-only access. Its `POST /todos` fails with a 403, which shows the smaller permissions.
- A post-provision step, run as the deploying admin, that creates the todo table and the database users for the groups and App Service C.
- A README in the demo folder and a new row in the root README's demo table.

Out of scope: private endpoints and other networking beyond firewall rules, CI/CD pipelines, Key Vault, production sizing and high availability, and migrating an existing database from SQL logins.

## Capabilities

### New Capabilities

- `azure-sql-database/passwordless`: the passwordless Azure SQL Database demo: Entra-only server authentication, Entra groups for admins, developers and apps, managed identity access from App Service, and per-app database permissions.

### Modified Capabilities

None. The demos created before OpenSpec have no specs.

## Impact

- New files only: `azure-sql-database/passwordless/` (Bicep in `infra/`, the .NET 10 API in `src/`, `azure.yaml`, a post-provision script, README) and one row in the root `README.md`.
- Deploying needs an Azure subscription and the right to create security groups in Microsoft Entra ID (the Graph Bicep extension creates them).
- Local tools for the post-provision step: Azure Developer CLI, Azure CLI and `sqlcmd` (go-sqlcmd).
- Costs while deployed: one Basic App Service plan and one serverless Azure SQL Database that pauses when idle.
