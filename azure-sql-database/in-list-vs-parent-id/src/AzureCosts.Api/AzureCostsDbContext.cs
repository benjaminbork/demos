using Microsoft.EntityFrameworkCore;

namespace AzureCosts.Api;

public sealed class AzureCostsDbContext(DbContextOptions<AzureCostsDbContext> options) : DbContext(options)
{
    public DbSet<Subscription> Subscriptions => Set<Subscription>();

    public DbSet<Resource> Resources => Set<Resource>();

    public DbSet<Cost> Costs => Set<Cost>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<Subscription>()
            .Property(s => s.SubscriptionId).ValueGeneratedNever();

        modelBuilder.Entity<Resource>(resource =>
        {
            resource.Property(r => r.ResourceId).ValueGeneratedNever();
            resource.Property(r => r.Name).HasMaxLength(100);
            resource.HasOne<Subscription>().WithMany().HasForeignKey(r => r.SubscriptionId);
        });

        modelBuilder.Entity<Cost>(cost =>
        {
            cost.HasKey(c => new { c.SubscriptionId, c.UsageDate, c.ResourceId });
            cost.Property(c => c.AmountEur).HasPrecision(9, 5);
            cost.HasOne<Resource>().WithMany().HasForeignKey(c => c.ResourceId);

            // SQL allows only one cascading delete path to Costs: the one through Resources.
            cost.HasOne<Subscription>().WithMany().HasForeignKey(c => c.SubscriptionId)
                .OnDelete(DeleteBehavior.NoAction);
        });
    }
}
