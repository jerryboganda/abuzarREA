# The reports that ask for a selection first (a "Selection List" dialog): picks one entry by its code and a start date in
# the classic and the rebuilt program alike, runs the report and compares the main window.  -ItemsFile: one
# "menu path|code[|start]" per line (the code is the alias the dialog searches for).  Twin test copies only.
#   powershell -File re-tools\parity_selected.ps1 -ItemsFile <file> -Out pbtest\selected
param(
  [Parameter(Mandatory)][string]$ItemsFile,
  [Parameter(Mandatory)][string]$Out,
  [string]$Old = 'C:\Projects\Abuzar\pbtest\oldrun',
  [string]$New = 'C:\Projects\Abuzar\pbtest\newrun',
  [string]$From = '011220240000',          # start date and time, typed over the dialog's own
  [int]$Wait = 20
)
$t = $PSScriptRoot
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path
$tsv = Join-Path $Out 'results.tsv'
if (-not (Test-Path $tsv)) { "item`tcode`told_selected`tnew_selected`told_windows`tnew_windows`tmain_difference" | Set-Content $tsv -Encoding utf8 }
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
function Restart-App([string]$f) {
  foreach ($try in 1..3) {                          # a login can land in the wrong field: start again
    $p = Get-App $f; if ($p) { $p | Stop-Process -Force -Confirm:$false; $p | Wait-Process -Timeout 30 }
    Start-Process (Join-Path $f 'abuzar.exe') -WorkingDirectory $f; Start-Sleep -Seconds 5
    Tool run_children.ps1 $f '-Window', 'Warning', '-Click', 'Yes' | Out-Null; Start-Sleep -Seconds 3   # "already running"
    Tool run_login.ps1 $f | Out-Null; Start-Sleep -Seconds 12
    if (-not ((Tool run_children.ps1 $f '-Window', 'Login') -match '^window ')) { return }
  }
}
# fills the open "Selection List" dialog; returns $true when a dialog was there
function Select-Entry([string]$f, [string]$code, [string]$start) {
  $lines = Tool run_children.ps1 $f '-Window', 'Selection List'
  $box = $null; $date = $null
  foreach ($l in $lines) {
    if (-not $box -and $l -match 'pbdw\d* visible=True at (\d+),(\d+) (\d+)x(\d+)' -and [int]$Matches[4] -ge 35 -and [int]$Matches[4] -le 60) { $box = [int]$Matches[1], [int]$Matches[2] }
    if ($l -match "Button visible=True at (\d+),(\d+) \S+ '&?Start Date:'") { $date = ([int]$Matches[1] + 75), ([int]$Matches[2] + 9) }
  }
  if (-not $box) { return $false }
  if ($date) {
    $at = "$($date[0]),$($date[1])"
    Tool run_click.ps1 $f '-Window', 'Selection List', '-X', $date[0], '-Y', $date[1] | Out-Null; Start-Sleep -Milliseconds 700
    Tool run_type.ps1 $f '-Window', 'Selection List', '-At', $at, '-Keys', 'Home' | Out-Null
    Tool run_type.ps1 $f '-Window', 'Selection List', '-At', $at, '-Text', $start | Out-Null
  }
  $x = $box[0] + 56; $y = $box[1] + 29
  Tool run_click.ps1 $f '-Window', 'Selection List', '-X', $x, '-Y', $y | Out-Null; Start-Sleep -Seconds 1
  Tool run_type.ps1 $f '-Window', 'Selection List', '-At', "$x,$y", '-Text', $code, '-Keys', 'Enter' | Out-Null; Start-Sleep -Seconds 2
  Tool run_type.ps1 $f '-Window', 'Selection List', '-At', "$($x + 85),$y", '-Keys', 'Enter' | Out-Null; Start-Sleep -Seconds 2
  return $true
}
$n = 0
foreach ($line in (Get-Content $ItemsFile -Encoding utf8)) {
  $n++
  $item, $code, $start = $line -split '\|'
  if (-not $start) { $start = $From }
  if (-not $item -or $done[$item]) { continue }
  $name = '{0:D3}' -f $n
  $selected = @{}
  foreach ($side in @(@('old', $Old), @('new', $New))) {
    $f = $side[1]
    Restart-App $f                                 # a dialog left over would spoil the next report
    Tool run_menu.ps1 $f '-Invoke', $item | Out-Null
    Start-Sleep -Seconds 5
    # a format box may come before the selection dialog: confirm it and look again
    $selected[$side[0]] = $false
    foreach ($round in 1..4) {
      if (Select-Entry $f $code $start) { $selected[$side[0]] = $true; break }
      Tool run_children.ps1 $f '-Class', '^FNWNS', '-Click', 'Ok' | Out-Null; Start-Sleep -Seconds 3
    }
    Tool run_shot.ps1 $f '-Out', "$Out\$name-$($side[0])-dialog" | Out-Null
    foreach ($round in 1..4) { Tool run_children.ps1 $f '-Class', '^FNWNS', '-Click', 'Ok' | Out-Null; Start-Sleep -Seconds 3 }
  }
  Start-Sleep -Seconds $Wait
  $seen = @{}; $main = @{}
  foreach ($side in @(@('old', $Old), @('new', $New))) {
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
  "$item`t$code`t$($selected.old)`t$($selected.new)`t$($seen.old)`t$($seen.new)`t$diff" | Add-Content $tsv -Encoding utf8
}
foreach ($f in $Old, $New) { $p = Get-App $f; if ($p) { $p | Stop-Process -Force -Confirm:$false } }
'selected reports finished'
