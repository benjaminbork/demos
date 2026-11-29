# Passwordless Azure SQL Database with Microsoft Entra ID 🔑

> [!NOTE]
> 📖 **Blog article:** [Go passwordless in Azure SQL Database](https://www.benjaminbork.com/blog/go-passwordless-in-azure-sql-database/)

Use Azure SQL Database **without a single password**. The logical server allows **Microsoft Entra authentication only**, so SQL logins are switched off. Admins, developers and apps all sign in with Entra ID, and their permissions come from **Entra groups**:

- **SQL Admins**: the server's Microsoft Entra admin. You join it when you run `azd up`.
- **SQL Devs**: read, write and change the schema.
- **SQL Apps**: read and write. App Service A and B are members through their managed identities.
- **App Service C** has its own database user with **read only** access, so its `POST /todos` returns 403.

The same .NET 10 todo API runs on all three App Services. Bicep creates the groups with the Microsoft Graph extension. A postprovision hook creates the table and the database users, because those live inside the database.

![Solution overview](solution-overview.png)

## Before you start ✅

- [Azure Developer CLI](https://aka.ms/azd) and [Azure CLI](https://aka.ms/azcli)
- [go-sqlcmd](https://aka.ms/go-sqlcmd) (`winget install sqlcmd`). The older ODBC `sqlcmd` can't sign in with your az login.
- The right to create security groups in your Microsoft Entra tenant

## Run 🚀

```bash
azd auth login
```

```bash
az login
```

```bash
azd up
```

Then try the three apps with [requests.http](src/Passwordless.Api/requests.http). `azd env get-values` shows their URLs.

## Clean up 🧹

```bash
azd down --purge
```

`azd down` doesn't delete the three Entra groups. Remove them with:

```bash
az ad group delete --group "SQL Admins (<env name>)"
az ad group delete --group "SQL Devs (<env name>)"
az ad group delete --group "SQL Apps (<env name>)"
```
