---------CLAUDE WAS USED FOR THIS AS FAILURES OCCURED (FOR SITE POLISH PURPOSES)-------
USE master;
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'neuralgig_app')
    CREATE LOGIN neuralgig_app WITH PASSWORD = 'Change-Me-2026!', CHECK_POLICY = ON;
GO
USE FreelanceDB;
GO
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'neuralgig_app')
    CREATE USER neuralgig_app FOR LOGIN neuralgig_app;
GO
-- read + write data and run the procedures; no permission to change the schema
ALTER ROLE db_datareader ADD MEMBER neuralgig_app;
ALTER ROLE db_datawriter ADD MEMBER neuralgig_app;
GRANT EXECUTE ON SCHEMA::dbo TO neuralgig_app;
GO
