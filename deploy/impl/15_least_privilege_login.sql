-- 15: database-scoped login for the program, instead of sa (docs/STATUS.md "Database login (roadmap D1)").
-- NOT RUN on the live server by anyone: the owner (or their DBA) runs it.  The same grants were proven on a test copy
-- with re-tools/pb_restricted_login.py (menu walk 208/208, Cash Sale posted).  Rollback: 15_least_privilege_login_rollback.sql
--
-- Run as an administrator; the password is typed at run time and stored nowhere by this script:
--   $p = Read-Host 'New password for waseela_app'      (no quotes or $ characters in it)
--   sqlcmd -S .\SQLEXPRESS2022 -E -C -b -v AppDb=<database> AppPassword="$p" -i deploy\impl\15_least_privilege_login.sql
-- Then, with the program closed:  python -I re-tools\pb_set_dblogin.py <program folder> waseela_app
--
-- Not covered by this login (an administrator does these): restore from inside the program, SQL Agent jobs.
SET NOCOUNT ON;
IF DB_ID(N'$(AppDb)') IS NULL RAISERROR('database $(AppDb) does not exist', 16, 1);
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'waseela_app')
    CREATE LOGIN [waseela_app] WITH PASSWORD = N'$(AppPassword)', CHECK_POLICY = ON, CHECK_EXPIRATION = OFF,
        DEFAULT_DATABASE = [$(AppDb)];
ELSE
    ALTER LOGIN [waseela_app] WITH PASSWORD = N'$(AppPassword)';
GO
USE [$(AppDb)];
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'waseela_app')
    CREATE USER [waseela_app] FOR LOGIN [waseela_app];
ALTER ROLE db_owner ADD MEMBER [waseela_app];
GO
-- The program numbers its sessions in tempdb.dbo.sysconns, and tempdb is rebuilt at every restart of SQL Server.  A
-- user in `model` is copied into tempdb at each restart.  Side effect: databases created from now on get the user too.
USE [model];
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'waseela_app')
    CREATE USER [waseela_app] FOR LOGIN [waseela_app];
ALTER ROLE db_ddladmin ADD MEMBER [waseela_app];
ALTER ROLE db_datareader ADD MEMBER [waseela_app];
ALTER ROLE db_datawriter ADD MEMBER [waseela_app];
GO
-- the same for the tempdb that exists now
USE [tempdb];
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'waseela_app')
    CREATE USER [waseela_app] FOR LOGIN [waseela_app];
ALTER ROLE db_ddladmin ADD MEMBER [waseela_app];
ALTER ROLE db_datareader ADD MEMBER [waseela_app];
ALTER ROLE db_datawriter ADD MEMBER [waseela_app];
GO
PRINT 'waseela_app ready';
