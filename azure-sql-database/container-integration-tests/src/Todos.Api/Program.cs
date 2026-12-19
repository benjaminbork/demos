using Microsoft.EntityFrameworkCore;
using Todos.Api;

var builder = WebApplication.CreateBuilder(args);

// No default value on purpose: the tests set it to the container they start,
// App Service to the Azure SQL Database (signed in with its managed identity).
var connectionString = builder.Configuration.GetConnectionString("Todos")
    ?? throw new InvalidOperationException("Set the ConnectionStrings:Todos connection string.");

builder.Services.AddDbContext<TodoDbContext>(options => options.UseAzureSql(connectionString));

var app = builder.Build();

// Create or update the schema before the first request, with the same code in the
// tests (against the container) and in Azure (against Azure SQL Database).
using (var scope = app.Services.CreateScope())
{
    scope.ServiceProvider.GetRequiredService<TodoDbContext>().Database.Migrate();
}

app.MapTodos();

app.Run();
