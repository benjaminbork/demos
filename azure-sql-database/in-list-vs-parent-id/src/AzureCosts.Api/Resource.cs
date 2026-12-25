namespace AzureCosts.Api;

// 50 subscriptions with 600 resources each: 30,000 rows
public record Resource(int ResourceId, int SubscriptionId, string Name);
