# Integration tests with the Azure SQL Database container 🧪

📖 **Blog article:** [Test against the real Azure SQL Database engine, for free](https://www.benjaminbork.com/blog/why-use-the-azure-sql-database-container-image/)

![Solution overview](solution-overview.svg)

## Deploy to Azure ☁️

Needs the [Azure Developer CLI](https://aka.ms/azd), the [Azure CLI](https://aka.ms/azcli) signed in, and [go-sqlcmd](https://aka.ms/go-sqlcmd).

```bash
azd up            # App Service (F1) + Azure SQL Database (Basic, about 5 USD a month)
azd down --purge  # removes everything again
```
