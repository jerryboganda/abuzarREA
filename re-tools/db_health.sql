-- Read-only health check of a Waseela database (roadmap I5 / B1).  Changes nothing.
-- usage: sqlcmd -S .\SQLEXPRESS2022 -E -C -d <database> -i re-tools\db_health.sql -W -s "|"
set nocount on;

-- 1. invoice / document counters: _TABMAXKEY holds the last key issued per table.  A counter BEHIND the largest key in
--    its table hands out a number that already exists (the failure found on the live database on 2026-11-02).
create table #counter (tab sysname, counter numeric(18, 0), max_key numeric(18, 0), problem varchar(40));
declare @tab sysname, @cnt numeric(18, 0), @pk sysname, @sql nvarchar(max), @mx numeric(18, 0);
declare c cursor local fast_forward for select rtrim(TABName), TABMAXKEY from _TABMAXKEY;
open c;
fetch next from c into @tab, @cnt;
while @@fetch_status = 0
begin
  set @pk = null;
  select @pk = col_name(ic.object_id, ic.column_id)
  from sys.tables t
  join sys.indexes i on i.object_id = t.object_id and i.is_primary_key = 1
  join sys.index_columns ic on ic.object_id = i.object_id and ic.index_id = i.index_id
  join sys.columns col on col.object_id = ic.object_id and col.column_id = ic.column_id
  join sys.types ty on ty.user_type_id = col.user_type_id
  where t.name = @tab and schema_name(t.schema_id) = 'dbo' and ty.name in ('int', 'bigint', 'numeric', 'decimal', 'smallint')
    and (select count(*) from sys.index_columns x where x.object_id = i.object_id and x.index_id = i.index_id) = 1;
  if @pk is not null
  begin
    set @mx = null;
    set @sql = N'select @m = max(' + quotename(@pk) + N') from dbo.' + quotename(@tab);
    exec sp_executesql @sql, N'@m numeric(18,0) output', @mx output;
    if @mx is not null and @mx > @cnt insert #counter values (@tab, @cnt, @mx, 'COUNTER BEHIND THE TABLE');
  end
  fetch next from c into @tab, @cnt;
end
close c; deallocate c;
select 'COUNTERS' section, tab, counter, max_key, problem from #counter order by problem, tab;
select 'COUNTERS checked' section, count(*) entries from _TABMAXKEY;

-- 2. size against the SQL Server Express limit (10 GB per database)
select 'SIZE' section, db_name() db, cast(sum(size) * 8 / 1024.0 as int) mb_total,
       cast(10240 - sum(size) * 8 / 1024.0 as int) mb_free_to_express_limit
from sys.database_files where type = 0;

-- 3. backups: newest full backup of this database
select 'BACKUP' section, max(backup_finish_date) last_full_backup,
       datediff(day, max(backup_finish_date), getdate()) days_old
from msdb.dbo.backupset where database_name = db_name() and type = 'D';

-- 4. integrity flags
select 'FK not trusted' section, count(*) n from sys.foreign_keys where is_not_trusted = 1;
select 'FK disabled' section, count(*) n from sys.foreign_keys where is_disabled = 1;
select 'indexes disabled' section, count(*) n from sys.indexes where is_disabled = 1;
select 'last transaction date' section, max(LastTransDate) lasttransdate from ServerDate;

-- 5. posting state: documents saved but not posted
select 'UNPOSTED sale invoices' section, count(*) n from SaleLedger where Posted <> 'Y' or Posted is null;
select 'UNPOSTED purchase invoices' section, count(*) n from PurLedger where Posted <> 'Y' or Posted is null;
drop table #counter;
