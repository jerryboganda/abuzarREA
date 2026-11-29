# (Re)creates test copies of the local database from a backup file and cuts every connection to the outside world in them:
# fiscal port and auto-fiscalize, FBR URLs, mail server, SMS provider.  Salesman prompts off and several sessions
# allowed, so scripted tests can run.  Only database names containing "test" or "parity" are accepted.
#   powershell -File re-tools\pb_testcopy.ps1 -Backup <file.bak> -Names WaseelaParityOld,WaseelaParityNew
param(
  [Parameter(Mandatory)][string]$Backup,
  [Parameter(Mandatory)][string[]]$Names,
  [string]$Server = '.\SQLEXPRESS2022'
)
$ErrorActionPreference = 'Stop'
function Invoke-Sql([string]$db, [string]$query) {
  $out = sqlcmd -S $Server -E -C -b -W -h -1 -s '|' -d $db -Q "SET NOCOUNT ON; $query"
  if ($LASTEXITCODE) { throw "sqlcmd failed: $($out -join ' ')" }
  return $out
}
$Names = $Names -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
$data = (Invoke-Sql master "SELECT CAST(SERVERPROPERTY('InstanceDefaultDataPath') AS nvarchar(300))") | Select-Object -First 1
$files = Invoke-Sql master "RESTORE FILELISTONLY FROM DISK=N'$Backup'" | ForEach-Object { $f = $_ -split '\|'; [pscustomobject]@{ Name = $f[0]; Type = $f[2] } }
foreach ($n in $Names) {
  if ($n -notmatch '(?i)test|parity' -or $n -notmatch '^\w+$') { throw "refused: '$n' is not a test copy name" }
  $i = 0
  $moves = foreach ($f in $files) { $i++; $ext = if ($f.Type -eq 'L') { "_$i.ldf" } else { "_$i.mdf" }; "MOVE N'$($f.Name)' TO N'$data$n$ext'" }
  Invoke-Sql master "IF DB_ID('$n') IS NOT NULL ALTER DATABASE [$n] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; RESTORE DATABASE [$n] FROM DISK=N'$Backup' WITH REPLACE, $($moves -join ', '); ALTER DATABASE [$n] SET RECOVERY SIMPLE; ALTER DATABASE [$n] SET MULTI_USER;" | Out-Null
  Invoke-Sql $n @"
UPDATE SoftwarePreferences SET PrefValue='59999' WHERE Name='FiscalizationAppPort';
UPDATE SoftwarePreferences SET PrefValue='N' WHERE Name IN ('AutoFiscalizeOnPosting','salesalesmanwindow','creditsaleaskuserpassword','POSSaleSalesmanWindow');
UPDATE SoftwarePreferences SET PrefValue='localhost.invalid' WHERE Name='SMTPServer';
UPDATE SoftwarePreferences SET PrefValue='' WHERE Name='WebSMSProvider';
UPDATE SoftwarePreferences SET PrefValue='http://localhost.invalid/blocked' WHERE Name LIKE 'FBR%URL';
UPDATE ConfigSetting SET VALUE='Y' WHERE Name='allow_multiple_session';
"@ | Out-Null
  $left = Invoke-Sql $n "SELECT COUNT(*) FROM SoftwarePreferences WHERE (Name='FiscalizationAppPort' AND PrefValue<>'59999') OR (Name='AutoFiscalizeOnPosting' AND PrefValue<>'N') OR (Name='SMTPServer' AND PrefValue<>'localhost.invalid') OR (Name LIKE 'FBR%URL' AND PrefValue NOT LIKE 'http://localhost.invalid%')"
  if ([int]($left | Select-Object -First 1) -ne 0) { throw "$n still points outside" }
  "$n restored and isolated"
}
