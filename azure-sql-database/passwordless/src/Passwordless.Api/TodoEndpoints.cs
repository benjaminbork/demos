using Microsoft.Data.SqlClient;

namespace Passwordless.Api;

public record Todo(Guid Id, string Title, bool IsComplete, DateTimeOffset CreatedAt);

public record TodoInput(string Title);

public static class TodoEndpoints
{
    public static void MapTodos(this IEndpointRouteBuilder app)
    {
        app.MapGet("/todos", async (Db db, CancellationToken ct) =>
        {
            await using var connection = await db.OpenAsync(ct);
            await using var command = new SqlCommand(
                "SELECT Id, Title, IsComplete, CreatedAt FROM dbo.Todos ORDER BY CreatedAt", connection);
            await using var reader = await command.ExecuteReaderAsync(ct);

            var todos = new List<Todo>();
            while (await reader.ReadAsync(ct))
            {
                todos.Add(new Todo(reader.GetGuid(0), reader.GetString(1), reader.GetBoolean(2), reader.GetDateTimeOffset(3)));
            }

            return Results.Ok(todos);
        });

        app.MapPost("/todos", async (TodoInput input, Db db, CancellationToken ct) =>
        {
            if (string.IsNullOrWhiteSpace(input.Title))
            {
                return Results.ValidationProblem(new Dictionary<string, string[]> { ["title"] = ["Title is required."] });
            }

            await using var connection = await db.OpenAsync(ct);
            await using var command = new SqlCommand(
                "INSERT INTO dbo.Todos (Title) OUTPUT inserted.Id, inserted.Title, inserted.IsComplete, inserted.CreatedAt VALUES (@title)",
                connection);
            command.Parameters.AddWithValue("@title", input.Title);
            await using var reader = await command.ExecuteReaderAsync(ct);
            await reader.ReadAsync(ct);

            var todo = new Todo(reader.GetGuid(0), reader.GetString(1), reader.GetBoolean(2), reader.GetDateTimeOffset(3));
            return Results.Created($"/todos/{todo.Id}", todo);
        });
    }

    // Shows who the database thinks we are, and which roles we hold
    // through our own user or through an Entra group.
    public static void MapWhoAmI(this IEndpointRouteBuilder app, string appName)
    {
        app.MapGet("/whoami", async (Db db, CancellationToken ct) =>
        {
            await using var connection = await db.OpenAsync(ct);
            await using var command = new SqlCommand(
                """
                SELECT SUSER_NAME(), USER_NAME(),
                       IS_ROLEMEMBER('db_owner'), IS_ROLEMEMBER('db_datareader'),
                       IS_ROLEMEMBER('db_datawriter'), IS_ROLEMEMBER('db_ddladmin')
                """, connection);
            await using var reader = await command.ExecuteReaderAsync(ct);
            await reader.ReadAsync(ct);

            string[] roleNames = ["db_owner", "db_datareader", "db_datawriter", "db_ddladmin"];
            var roles = roleNames.Where((_, i) => !reader.IsDBNull(i + 2) && reader.GetInt32(i + 2) == 1).ToArray();

            return Results.Ok(new
            {
                app = appName,
                login = reader.GetString(0),
                databaseUser = reader.GetString(1),
                roles,
            });
        });
    }
}
