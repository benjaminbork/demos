using Microsoft.EntityFrameworkCore;

namespace AzureCosts.Api;

public static class CostEndpoints
{
    public static void MapCosts(this IEndpointRouteBuilder app)
    {
        // Slow: loads the subscription's 600 resource IDs and sends every one of them back as a parameter.
        app.MapGet("/slow/subscriptions/{subscriptionId:int}/top-costs",
            async (int subscriptionId, AzureCostsDbContext db, CancellationToken ct) =>
            {
                var resourceIds = await db.Resources
                    .Where(r => r.SubscriptionId == subscriptionId)
                    .Select(r => r.ResourceId)
                    .ToListAsync(ct);

                return await db.Costs
                    .Where(c => resourceIds.Contains(c.ResourceId))
                    .OrderByDescending(c => c.AmountEur)
                    .Take(20)
                    .ToListAsync(ct);
            });

        // Fast: the same query, filtered by the ID of the parent, the subscription.
        app.MapGet("/fast/subscriptions/{subscriptionId:int}/top-costs",
            async (int subscriptionId, AzureCostsDbContext db, CancellationToken ct) =>
                await db.Costs
                    .Where(c => c.SubscriptionId == subscriptionId)
                    .OrderByDescending(c => c.AmountEur)
                    .Take(20)
                    .ToListAsync(ct));
    }
}
