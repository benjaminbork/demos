-- The App Service's database user: its managed identity, by the app's name.
-- Runs as you, the server's Microsoft Entra admin. Safe to run again: it checks first.
-- sqlcmd variable: AppName
IF DATABASE_PRINCIPAL_ID(N'$(AppName)') IS NULL
    CREATE USER [$(AppName)] FROM EXTERNAL PROVIDER;
ALTER ROLE db_datareader ADD MEMBER [$(AppName)];
ALTER ROLE db_datawriter ADD MEMBER [$(AppName)];
-- The app applies its EF Core migrations at startup, so it may also change the schema.
-- Demo shortcut: in production, run migrations in a separate step with its own identity.
ALTER ROLE db_ddladmin ADD MEMBER [$(AppName)];
