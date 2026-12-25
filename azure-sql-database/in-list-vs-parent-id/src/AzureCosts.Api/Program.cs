using AzureCosts.Api;
using Microsoft.EntityFrameworkCore;

var builder = WebApplication.CreateBuilder(args);

// No default value on purpose: the connection string contains the container's sa password.
var connectionString = builder.Configuration.GetConnectionString("AzureCosts")
    ?? throw new InvalidOperationException("Set the ConnectionStrings:AzureCosts connection string.");

builder.Services.AddDbContext<AzureCostsDbContext>(options => options.UseAzureSql(connectionString));

var app = builder.Build();

// The first start creates the database and fills it with 10.95 million costs,
// which takes longer than the default command timeout of 30 seconds.
using (var scope = app.Services.CreateScope())
{
    var database = scope.ServiceProvider.GetRequiredService<AzureCostsDbContext>().Database;
    database.SetCommandTimeout(TimeSpan.FromMinutes(5));
    database.Migrate();
}

app.MapCosts();

app.Run();
