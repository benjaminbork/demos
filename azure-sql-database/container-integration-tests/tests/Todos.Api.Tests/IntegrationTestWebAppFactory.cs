using System.Security.Cryptography;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Data.SqlClient;
using Testcontainers.MsSql;

namespace Todos.Api.Tests;

// The factory owns the Azure SQL Database container and points the API at it,
// the pattern from Milan Jovanović's "Testcontainers Best Practices for .NET Integration Testing".
// All tests of a class that uses it share one container.
public sealed class IntegrationTestWebAppFactory : WebApplicationFactory<Program>, IAsyncLifetime
{
    private readonly MsSqlContainer _sqlContainer = new MsSqlBuilder("mcr.microsoft.com/mssql/azure-sql-db-server:latest")
        // A new random sa password for every run. It lives only as long as the container.
        .WithPassword($"Aa1!{RandomNumberGenerator.GetHexString(24)}")
        .Build();

    private string _connectionString = "";

    public async ValueTask InitializeAsync()
    {
        await _sqlContainer.StartAsync();

        // The container has no todos database yet. The API creates it, with its table,
        // when it starts and applies its EF Core migrations, as it does in Azure.
        _connectionString = new SqlConnectionStringBuilder(_sqlContainer.GetConnectionString())
        {
            InitialCatalog = "todos",
        }.ConnectionString;
    }

    // Runs when a test first creates a client, after InitializeAsync.
    // The API reads this setting like any other connection string; its DI registrations stay as they are.
    protected override void ConfigureWebHost(IWebHostBuilder builder) =>
        builder.UseSetting("ConnectionStrings:Todos", _connectionString);

    public override async ValueTask DisposeAsync()
    {
        await base.DisposeAsync();
        await _sqlContainer.DisposeAsync();
    }
}
