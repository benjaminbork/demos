using System.Net;
using System.Net.Http.Json;

namespace Todos.Api.Tests;

// Each test creates its own todo, so the tests pass in any order and on their own.
public sealed class TodoApiTests(IntegrationTestWebAppFactory factory) : IClassFixture<IntegrationTestWebAppFactory>
{
    private readonly HttpClient _client = factory.CreateClient();
    private readonly CancellationToken _ct = TestContext.Current.CancellationToken;

    [Fact]
    public async Task Should_ReturnCreatedTodo_WhenTitleIsPosted()
    {
        // Arrange
        var request = new CreateTodo("Write the blog post");

        // Act
        var response = await _client.PostAsJsonAsync("/todos", request, _ct);

        // Assert
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        var todo = await response.Content.ReadFromJsonAsync<Todo>(_ct);
        Assert.NotNull(todo);
        Assert.NotEqual(Guid.Empty, todo.Id);
        Assert.Equal("Write the blog post", todo.Title);
        Assert.False(todo.IsComplete);
        Assert.Equal($"/todos/{todo.Id}", response.Headers.Location?.OriginalString);
    }

    [Fact]
    public async Task Should_ReturnTodo_WhenTodoExists()
    {
        // Arrange
        var created = await CreateTodoAsync("Pull the container image");

        // Act
        var todo = await _client.GetFromJsonAsync<Todo>($"/todos/{created.Id}", _ct);

        // Assert
        Assert.Equal(created, todo);
    }

    [Fact]
    public async Task Should_UpdateTodo_WhenTodoExists()
    {
        // Arrange
        var created = await CreateTodoAsync("Run the tests");
        var request = new UpdateTodo("Run the tests locally", IsComplete: true);

        // Act
        var response = await _client.PutAsJsonAsync($"/todos/{created.Id}", request, _ct);

        // Assert
        Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        var todo = await _client.GetFromJsonAsync<Todo>($"/todos/{created.Id}", _ct);
        Assert.NotNull(todo);
        Assert.Equal("Run the tests locally", todo.Title);
        Assert.True(todo.IsComplete);
    }

    [Fact]
    public async Task Should_DeleteTodo_WhenTodoExists()
    {
        // Arrange
        var created = await CreateTodoAsync("Delete me");

        // Act
        var response = await _client.DeleteAsync($"/todos/{created.Id}", _ct);

        // Assert
        Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        var get = await _client.GetAsync($"/todos/{created.Id}", _ct);
        Assert.Equal(HttpStatusCode.NotFound, get.StatusCode);
    }

    private async Task<Todo> CreateTodoAsync(string title)
    {
        var response = await _client.PostAsJsonAsync("/todos", new CreateTodo(title), _ct);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<Todo>(_ct))!;
    }
}
