-- Row-level comparison of two copies of the Waseela database that started identical (parity test old exe vs new exe).
-- usage: sqlcmd -S .\SQLEXPRESS2022 -E -C -v A=WaseelaParityOld B=WaseelaParityNew -i re-tools\db_compare.sql -W -s "|"
-- For every user table of A: rows only in A, rows only in B (EXCEPT over all comparable columns; text/ntext/image/xml
-- columns are left out).  Lists only the tables that differ.
set nocount on;
declare @t sysname, @s sysname, @cols nvarchar(max), @sql nvarchar(max), @a int, @b int;
create table #res (tbl sysname, only_in_a int, only_in_b int);
declare c cursor local fast_forward for
  select s.name, t.name from [$(A)].sys.tables t join [$(A)].sys.schemas s on s.schema_id = t.schema_id order by t.name;
open c;
fetch next from c into @s, @t;
while @@fetch_status = 0
begin
  select @cols = null;
  select @cols = stuff((select ',' + quotename(c.name)
                        from [$(A)].sys.columns c
                        join [$(A)].sys.types ty on ty.user_type_id = c.user_type_id
                        join [$(A)].sys.tables tt on tt.object_id = c.object_id
                        join [$(A)].sys.schemas ss on ss.schema_id = tt.schema_id
                        where tt.name = @t and ss.name = @s
                          and ty.name not in ('text', 'ntext', 'image', 'xml', 'timestamp', 'rowversion', 'sql_variant', 'geography', 'geometry', 'hierarchyid')
                          and c.is_computed = 0
                        order by c.column_id for xml path('')), 1, 1, '');
  if @cols is not null and exists (select 1 from [$(B)].sys.tables tb join [$(B)].sys.schemas sb on sb.schema_id = tb.schema_id where tb.name = @t and sb.name = @s)
  begin
    set @sql = N'select @a = count(*) from (select ' + @cols + N' from [$(A)].' + quotename(@s) + N'.' + quotename(@t)
             + N' except select ' + @cols + N' from [$(B)].' + quotename(@s) + N'.' + quotename(@t) + N') x;'
             + N'select @b = count(*) from (select ' + @cols + N' from [$(B)].' + quotename(@s) + N'.' + quotename(@t)
             + N' except select ' + @cols + N' from [$(A)].' + quotename(@s) + N'.' + quotename(@t) + N') x;';
    begin try
      exec sp_executesql @sql, N'@a int output, @b int output', @a output, @b output;
      if @a <> 0 or @b <> 0 insert #res values (@t, @a, @b);
    end try
    begin catch
      insert #res values (@t + ' (' + left(error_message(), 80) + ')', -1, -1);
    end catch
  end
  fetch next from c into @s, @t;
end
close c; deallocate c;
select * from #res order by tbl;
