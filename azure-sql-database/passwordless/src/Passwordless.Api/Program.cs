using Microsoft.AspNetCore.Diagnostics;
using Microsoft.Data.SqlClient;
using Passwordless.Api;

var builder = WebApplication.CreateBuilder(args);

// "Authentication=Active Directory Default" and no password: in App Service this is
// the app's managed identity, locally it's your az login.
var connectionString = builder.Configuration.GetConnectionString("Todos")
    ?? throw new InvalidOperationException("Set the ConnectionStrings:Todos connection string.");

builder.Services.AddSingleton(new Db(connectionString));
builder.Services.AddProblemDetails();

var app = builder.Build();

app.UseExceptionHandler(errorApp => errorApp.Run(async context =>
{
    var exception = context.Features.Get<IExceptionHandlerFeature>()?.Error;

    // 229 = "The INSERT permission was denied on the object ...": the identity signed in,
    // but its database user has no role that allows this.
    if (exception is SqlException { Number: 229 } sqlEx)
    {
        await Results.Problem(
            title: "The database denied the request",
            detail: sqlEx.Message,
            statusCode: StatusCodes.Status403Forbidden).ExecuteAsync(context);
        return;
    }

    await Results.Problem(statusCode: StatusCodes.Status500InternalServerError).ExecuteAsync(context);
}));

app.MapGet("/health", () => Results.Ok(new { status = "ok" }));

app.MapWhoAmI(app.Configuration["App:Name"] ?? "local");
app.MapTodos();

app.Run();
