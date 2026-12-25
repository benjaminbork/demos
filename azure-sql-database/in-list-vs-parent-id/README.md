# IN list vs parent ID 💶

📖 **Blog article:** [Why you should avoid Contains with long lists in EF Core](https://www.benjaminbork.com/blog/why-you-should-avoid-contains-with-long-lists-in-ef-core/)

Two endpoints return the same 20 most expensive costs of one Azure subscription. The slow one sends the subscription's 600 resource IDs as parameters, the fast one only sends the subscription ID. The data is made up.

## Run 🚀

Needs Docker and the .NET 11 SDK. Choose your own password first:

```powershell
$env:MSSQL_SA_PASSWORD = '<your password>'
```

```powershell
docker run -d --name azure-costs-sql -e ACCEPT_EULA=Y -e MSSQL_SA_PASSWORD -p 127.0.0.1:14333:1433 mcr.microsoft.com/mssql/azure-sql-db-server:latest
```

```powershell
$env:ConnectionStrings__AzureCosts = "Server=127.0.0.1,14333;Database=AzureCosts;User ID=sa;Password=$env:MSSQL_SA_PASSWORD;TrustServerCertificate=true"
```

```powershell
dotnet run --project src/AzureCosts.Api -c Release --urls http://localhost:5080
```

The first start creates the database and its three tables with an EF Core migration (10.95 million cost rows, takes about a minute). While the container is still starting, the console shows a few connection errors, and the API tries again on its own. When the console shows `Now listening on: http://localhost:5080`, call both endpoints:

- http://localhost:5080/slow/subscriptions/42/top-costs
- http://localhost:5080/fast/subscriptions/42/top-costs

## See the slow query 🔎

Install [sp_QuickieStore](https://github.com/erikdarlingdata/DarlingData/tree/main/sp_QuickieStore) in the `AzureCosts` database. Query Store also recorded the setup, and by default it skips fast queries that only ran a few times. So let it record every query and clear it once:

```sql
ALTER DATABASE CURRENT SET QUERY_STORE (QUERY_CAPTURE_MODE = ALL);
ALTER DATABASE CURRENT SET QUERY_STORE CLEAR;
```

Call both endpoints a few times, then run:

```sql
EXEC dbo.sp_QuickieStore
    @database_name = N'AzureCosts',
    @query_text_search = N'AmountEur',
    @format_output = 0;
```

## Clean up 🧹

```powershell
docker rm -f azure-costs-sql
```
