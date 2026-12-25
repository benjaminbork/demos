namespace AzureCosts.Api;

// One row per resource and day for a year: 10,950,000 rows
public record Cost(int SubscriptionId, DateOnly UsageDate, int ResourceId, decimal AmountEur);
