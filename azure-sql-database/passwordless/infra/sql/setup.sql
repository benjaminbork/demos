-- Runs as a member of the Admins group (the server's Microsoft Entra admin).
-- Safe to run again: every step checks first.
-- sqlcmd variables: AppGroup, DevsGroup, AppC

-- The table the todo API reads and writes
IF OBJECT_ID(N'dbo.Todos', N'U') IS NULL
    CREATE TABLE dbo.Todos
    (
        Id         uniqueidentifier NOT NULL CONSTRAINT PK_Todos PRIMARY KEY DEFAULT NEWID(),
        Title      nvarchar(200)    NOT NULL,
        IsComplete bit              NOT NULL CONSTRAINT DF_Todos_IsComplete DEFAULT 0,
        CreatedAt  datetimeoffset   NOT NULL CONSTRAINT DF_Todos_CreatedAt DEFAULT SYSDATETIMEOFFSET()
    );
GO

-- App Service A and B: read and write through the App group
IF DATABASE_PRINCIPAL_ID(N'$(AppGroup)') IS NULL
    CREATE USER [$(AppGroup)] FROM EXTERNAL PROVIDER;
ALTER ROLE db_datareader ADD MEMBER [$(AppGroup)];
ALTER ROLE db_datawriter ADD MEMBER [$(AppGroup)];
GO

-- Developers: read, write and change the schema, but no user management
IF DATABASE_PRINCIPAL_ID(N'$(DevsGroup)') IS NULL
    CREATE USER [$(DevsGroup)] FROM EXTERNAL PROVIDER;
ALTER ROLE db_datareader ADD MEMBER [$(DevsGroup)];
ALTER ROLE db_datawriter ADD MEMBER [$(DevsGroup)];
ALTER ROLE db_ddladmin ADD MEMBER [$(DevsGroup)];
GO

-- App Service C: its own user, read only
IF DATABASE_PRINCIPAL_ID(N'$(AppC)') IS NULL
    CREATE USER [$(AppC)] FROM EXTERNAL PROVIDER;
ALTER ROLE db_datareader ADD MEMBER [$(AppC)];
GO
