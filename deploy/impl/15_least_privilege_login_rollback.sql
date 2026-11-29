-- Rollback of 15_least_privilege_login.sql.  First put the program folder back (delete dblogin.txt, restore the saved
-- mgmtcomp.pbd), close the program, then run as an administrator:
--   sqlcmd -S .\SQLEXPRESS2022 -E -C -b -v AppDb=<database> -i deploy\impl\15_least_privilege_login_rollback.sql
SET NOCOUNT ON;
GO
USE [$(AppDb)];
IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'waseela_app') DROP USER [waseela_app];
GO
USE [model];
IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'waseela_app') DROP USER [waseela_app];
GO
USE [tempdb];
IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'waseela_app') DROP USER [waseela_app];
GO
USE [master];
IF EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'waseela_app') DROP LOGIN [waseela_app];
PRINT 'waseela_app removed';
