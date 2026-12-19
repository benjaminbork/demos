using Microsoft.EntityFrameworkCore;

namespace Todos.Api;

public record Todo(Guid Id, string Title, bool IsComplete, DateTimeOffset CreatedAt);

public record CreateTodo(string Title);

public record UpdateTodo(string Title, bool IsComplete);

public static class TodoEndpoints
{
    public static void MapTodos(this IEndpointRouteBuilder app)
    {
        app.MapPost("/todos", async (CreateTodo input, TodoDbContext db, CancellationToken ct) =>
        {
            // EF Core generates the Id; the database sets CreatedAt.
            var todo = new Todo(Guid.Empty, input.Title, IsComplete: false, CreatedAt: default);
            db.Todos.Add(todo);
            await db.SaveChangesAsync(ct);

            return Results.Created($"/todos/{todo.Id}", todo);
        });

        app.MapGet("/todos/{id:guid}", async (Guid id, TodoDbContext db, CancellationToken ct) =>
            await db.Todos.AsNoTracking().FirstOrDefaultAsync(t => t.Id == id, ct) is { } todo
                ? Results.Ok(todo)
                : Results.NotFound());

        app.MapPut("/todos/{id:guid}", async (Guid id, UpdateTodo input, TodoDbContext db, CancellationToken ct) =>
        {
            var updated = await db.Todos
                .Where(t => t.Id == id)
                .ExecuteUpdateAsync(set => set
                    .SetProperty(t => t.Title, input.Title)
                    .SetProperty(t => t.IsComplete, input.IsComplete), ct);

            return updated == 1 ? Results.NoContent() : Results.NotFound();
        });

        app.MapDelete("/todos/{id:guid}", async (Guid id, TodoDbContext db, CancellationToken ct) =>
        {
            var deleted = await db.Todos.Where(t => t.Id == id).ExecuteDeleteAsync(ct);

            return deleted == 1 ? Results.NoContent() : Results.NotFound();
        });
    }
}
