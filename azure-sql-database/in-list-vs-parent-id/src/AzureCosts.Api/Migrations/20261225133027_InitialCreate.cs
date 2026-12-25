using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AzureCosts.Api.Migrations;

/// <inheritdoc />
public partial class _20261225133027_InitialCreate : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "Subscriptions",
            columns: table => new
            {
                SubscriptionId = table.Column<int>(type: "int", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Subscriptions", x => x.SubscriptionId);
            });

        migrationBuilder.CreateTable(
            name: "Resources",
            columns: table => new
            {
                ResourceId = table.Column<int>(type: "int", nullable: false),
                SubscriptionId = table.Column<int>(type: "int", nullable: false),
                Name = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Resources", x => x.ResourceId);
                table.ForeignKey(
                    name: "FK_Resources_Subscriptions_SubscriptionId",
                    column: x => x.SubscriptionId,
                    principalTable: "Subscriptions",
                    principalColumn: "SubscriptionId",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "Costs",
            columns: table => new
            {
                SubscriptionId = table.Column<int>(type: "int", nullable: false),
                UsageDate = table.Column<DateOnly>(type: "date", nullable: false),
                ResourceId = table.Column<int>(type: "int", nullable: false),
                AmountEur = table.Column<decimal>(type: "decimal(9,5)", precision: 9, scale: 5, nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Costs", x => new { x.SubscriptionId, x.UsageDate, x.ResourceId });
                table.ForeignKey(
                    name: "FK_Costs_Resources_ResourceId",
                    column: x => x.ResourceId,
                    principalTable: "Resources",
                    principalColumn: "ResourceId",
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_Costs_Subscriptions_SubscriptionId",
                    column: x => x.SubscriptionId,
                    principalTable: "Subscriptions",
                    principalColumn: "SubscriptionId");
            });

        // Added by hand: SQL creates the rows inside the database, before the indexes.
        migrationBuilder.Sql(
            """
            INSERT INTO Subscriptions (SubscriptionId)
            SELECT value FROM GENERATE_SERIES(1, 50);
            """);

        // 600 resources in each subscription: 30,000 resources
        migrationBuilder.Sql(
            """
            INSERT INTO Resources (ResourceId, SubscriptionId, Name)
            SELECT  s.value,
                    (s.value - 1) / 600 + 1,
                    CONCAT(CHOOSE(s.value % 5 + 1, N'sql', N'app', N'vm', N'st', N'kv'), N'-', s.value)
            FROM GENERATE_SERIES(1, 30000) AS s;
            """);

        // One cost row per resource and day for a year: 10,950,000 costs.
        // Small and large subscriptions: a resource costs up to 10 EUR a day in the smallest, up to 100 EUR in the largest.
        migrationBuilder.Sql(
            """
            INSERT INTO Costs (SubscriptionId, UsageDate, ResourceId, AmountEur)
            SELECT  r.SubscriptionId,
                    DATEADD(DAY, d.value, CAST('2025-12-01' AS DATE)),
                    r.ResourceId,
                    (r.SubscriptionId % 10 + 1)
                        * ((CAST(r.ResourceId AS BIGINT) * 365 + d.value) * 48271 % 1000003) / 100000.0
            FROM Resources AS r
            CROSS JOIN GENERATE_SERIES(0, 364) AS d;
            """);

        migrationBuilder.CreateIndex(
            name: "IX_Costs_ResourceId",
            table: "Costs",
            column: "ResourceId");

        migrationBuilder.CreateIndex(
            name: "IX_Resources_SubscriptionId",
            table: "Resources",
            column: "SubscriptionId");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "Costs");

        migrationBuilder.DropTable(
            name: "Resources");

        migrationBuilder.DropTable(
            name: "Subscriptions");
    }
}
