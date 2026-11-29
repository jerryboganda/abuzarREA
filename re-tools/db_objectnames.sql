-- Object names stored as DATA: every distinct value of a text column that looks like a window / DataWindow / menu name
-- (w_..., d_..., ddd_..., m_...).  Read-only.  The program can open such objects by name at run time, so a static
-- reachability analysis of the source must add these as roots.
-- usage: sqlcmd -S .\SQLEXPRESS2022 -E -C -d <database> -i re-tools\db_objectnames.sql -W -s "|" -h -1
set nocount on;
create table #n (tbl sysname, col sysname, v nvarchar(200));
declare @t sysname, @c sysname, @sql nvarchar(max);
declare k cursor local fast_forward for
  select t.name, c.name from sys.tables t join sys.columns c on c.object_id = t.object_id
  join sys.types ty on ty.user_type_id = c.user_type_id
  where ty.name in ('char', 'varchar', 'nchar', 'nvarchar') and (c.max_length between 3 and 200 or c.max_length = -1) and t.is_ms_shipped = 0;
open k;
fetch next from k into @t, @c;
while @@fetch_status = 0
begin
  set @sql = N'insert #n select distinct top 5000 ' + quotename(@t, '''') + N', ' + quotename(@c, '''') + N', rtrim(cast(' + quotename(@c)
           + N' as nvarchar(200))) from dbo.' + quotename(@t) + N' where ' + quotename(@c) + N' like ''w[_]%'' or ' + quotename(@c)
           + N' like ''d[_]%'' or ' + quotename(@c) + N' like ''ddd[_]%'' or ' + quotename(@c) + N' like ''m[_]%'' or ' + quotename(@c)
           + N' like ''f[_]%'' or ' + quotename(@c) + N' like ''u[_]%''';
  begin try exec sp_executesql @sql; end try begin catch end catch
  fetch next from k into @t, @c;
end
close k; deallocate k;
select tbl, col, v from #n where v not like '% %' order by tbl, col, v;
drop table #n;
