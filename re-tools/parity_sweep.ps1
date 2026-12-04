# Opens every report of -ItemsFile (one menu path per line) in the classic and the rebuilt program at the same time,
# with its default arguments, and records what each shows: the windows (titles, message box texts) and the differing
# pixels of the main window.  Starts both programs again when a report leaves a window open or a program ends.  Items
# already in -Out are skipped, so the sweep can be resumed.  Twin test copies only; RePrinting items are left out.
#   powershell -File re-tools\parity_sweep.ps1 -ItemsFile pbtest\report-items.txt -Out pbtest\sweep
param(
  [Parameter(Mandatory)][string]$ItemsFile,
  [Parameter(Mandatory)][string]$Out,
  [string]$Old = 'C:\Projects\Abuzar\pbtest\oldrun',
  [string]$New = 'C:\Projects\Abuzar\pbtest\newrun',
  [int]$Wait = 12
)
$t = $PSScriptRoot
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path
$tsv = Join-Path $Out 'results.tsv'
if (-not (Test-Path $tsv)) { "item`told_windows`tnew_windows`tmain_difference" | Set-Content $tsv -Encoding utf8 }
$done = @{}
Get-Content $tsv -Encoding utf8 | Select-Object -Skip 1 | ForEach-Object { $done[($_ -split "`t")[0]] = 1 }
function Tool([string]$script, [string]$folder, [string[]]$rest) { powershell -NoProfile -ExecutionPolicy Bypass -File "$t\$script" -Folder $folder @rest }
function Get-App([string]$folder) {
  if ([string]::IsNullOrWhiteSpace($folder)) { return @() }
  $prefix = $folder.TrimEnd('\') + '\'
  @(Get-Process abuzar -ErrorAction SilentlyContinue | Where-Object {
    $path = $null
    try { $path = $_.Path } catch { $path = $null }
    -not [string]::IsNullOrEmpty($path) -and $path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)
  })
}
function Restart-Both {
  foreach ($f in $Old, $New) { $p = Get-App $f; if ($p) { $p | Stop-Process -Force -Confirm:$false; $p | Wait-Process -Timeout 30 } }
  foreach ($f in $Old, $New) {
    foreach ($try in 1..3) {                        # a login can land in the wrong field: start again
      $p = Get-App $f; if ($p) { $p | Stop-Process -Force -Confirm:$false; $p | Wait-Process -Timeout 30 }
      Start-Process (Join-Path $f 'abuzar.exe') -WorkingDirectory $f; Start-Sleep -Seconds 5
      Tool run_children.ps1 $f '-Window', 'Warning', '-Click', 'Yes' | Out-Null; Start-Sleep -Seconds 3   # "already running"
      Tool run_login.ps1 $f | Out-Null; Start-Sleep -Seconds 12
      if (-not ((Tool run_children.ps1 $f '-Window', 'Login') -match '^window ')) { break }
    }
  }
}
$clean = $false
$n = 0
foreach ($item in (Get-Content $ItemsFile -Encoding utf8)) {
  $n++
  if (-not $item -or $item -match '^Reports/RePrinting/' -or $done[$item]) { continue }
  if (-not $clean -or -not (Get-App $Old) -or -not (Get-App $New)) { Restart-Both }
  $name = '{0:D3}' -f $n
  foreach ($f in $Old, $New) { Tool run_closetop.ps1 $f '-Sheets' | Out-Null }
  Start-Sleep -Seconds 1
  foreach ($f in $Old, $New) { Tool run_menu.ps1 $f '-Invoke', $item | Out-Null }
  foreach ($round in 1..5) {
    Start-Sleep -Seconds 3
    foreach ($f in $Old, $New) { Tool run_children.ps1 $f '-Class', '^FNWNS', '-Click', 'Ok' | Out-Null }
  }
  Start-Sleep -Seconds $Wait
  $seen = @{}; $main = @{}
  foreach ($side in @(@('old', $Old), @('new', $New))) {
    Remove-Item "$Out\$name-$($side[0])-*.png" -ErrorAction SilentlyContinue
    $lines = Tool run_shot.ps1 $side[1] '-Out', "$Out\$name-$($side[0])"
    $windows = foreach ($l in $lines) {
      if ($l -match "window \d+ class=(\S+) title='(.*)' rect=\S+ (\d+)x(\d+) (.*\.png)") {
        $cls = $Matches[1]; $title = $Matches[2]; $png = $Matches[5]
        if ($cls -match '^FNWND') { $main[$side[0]] = $png; $title -replace '^.*? - \[', '[' -replace '\d\d/\d\d/\d\d.*$', '' } else { $title }
      }
    }
    $seen[$side[0]] = if ($windows) { @($windows) -join ' | ' } else { '(not running)' }
  }
  $diff = if ($main.old -and $main.new) { python "$t\png_compare.py" $main.old $main.new } else { 'no picture' }
  "$item`t$($seen.old)`t$($seen.new)`t$diff" | Add-Content $tsv -Encoding utf8
  # a window left open (message box, unanswered dialog) would spoil the next report
  $clean = ($seen.old -notmatch '\|') -and ($seen.new -notmatch '\|')
}
foreach ($f in $Old, $New) { $p = Get-App $f; if ($p) { $p | Stop-Process -Force -Confirm:$false } }
'sweep finished'
