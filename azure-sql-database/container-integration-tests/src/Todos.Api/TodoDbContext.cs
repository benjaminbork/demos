using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;

namespace Todos.Api;

public sealed class TodoDbContext(DbContextOptions<TodoDbContext> options) : DbContext(options)
{
    public DbSet<Todo> Todos => Set<Todo>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        // The same table as the passwordless demo: dbo.Todos.
        modelBuilder.Entity<Todo>(todo =>
        {
            todo.ToTable("Todos");
            todo.HasKey(t => t.Id);
            todo.Property(t => t.Title).HasMaxLength(200);
            todo.Property(t => t.CreatedAt).HasDefaultValueSql("SYSDATETIMEOFFSET()");
        });
    }
}

// Only for "dotnet ef migrations add": Program.cs needs a real connection string,
// creating a migration needs none. This placeholder is never used to connect.
public sealed class TodoDbContextDesignTimeFactory : IDesignTimeDbContextFactory<TodoDbContext>
{
    public TodoDbContext CreateDbContext(string[] args) =>
        new(new DbContextOptionsBuilder<TodoDbContext>()
            .UseAzureSql("Server=localhost;Database=todos")
            .Options);
}
