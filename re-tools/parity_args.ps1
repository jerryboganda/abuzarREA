# The reports that ask for typed arguments first (a "Specify Retrieval Arguements" window): fills the window the same
# way in the classic and the rebuilt program, runs the report and compares the main window.  Twin test copies only.
# -ItemsFile: one "menu path|step;step;..." per line.  Steps, controls counted top to bottom among the visible ones:
#   click:<class regex>:<n>:<dx>,<dy>   click inside the n-th control (that point is where the next steps type)
#   type:<text>     keys:<Home,Tab,...>     down:<n>:<count>[:<class>]  (arrow keys on the n-th combo box)
#   popup:<x>,<y>                       click inside an open drop-down list (its own top-level window)
#   button:<caption>     wait:<seconds>
#   powershell -File re-tools\parity_args.ps1 -ItemsFile <file> -Out pbtest\args
param(
  [Parameter(Mandatory)][string]$ItemsFile,
  [Parameter(Mandatory)][string]$Out,
  [string]$Old = 'C:\Projects\Abuzar\pbtest\oldrun',
  [string]$New = 'C:\Projects\Abuzar\pbtest\newrun',
  [int]$Wait = 30
)
$t = $PSScriptRoot
$title = 'Specify Retrieval Arguements'
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Combo {
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr w, IntPtr l);
}
"@
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path
$tsv = Join-Path $Out 'results.tsv'
if (-not (Test-Path $tsv)) { "item`told_filled`tnew_filled`told_windows`tnew_windows`tmain_difference" | Set-Content $tsv -Encoding utf8 }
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
# the n-th visible control of a class in the argument window: @(x, y) of its top left corner
function Find-Control([string[]]$lines, [string]$class, [int]$n) {
  $found = foreach ($l in $lines) {
    if ($l -match '^\s+(\S+) visible=True at (-?\d+),(-?\d+) ') {
      $c, $x, $y = $Matches[1], [int]$Matches[2], [int]$Matches[3]            # the next -match overwrites $Matches
      if ($c -match $class) { [pscustomobject]@{ x = $x; y = $y } }
    }
  }
  @($found | Sort-Object y, x)[$n - 1]
}
function Invoke-Steps([string]$f, [string]$steps) {
  $point = $null
  foreach ($step in ($steps -split ';' | Where-Object { $_ })) {
    $verb, $a, $b, $c = $step -split ':'
    switch ($verb) {
      'click' {
        $k = Find-Control (Tool run_children.ps1 $f '-Window', $title) $a ([int]$b)
        if (-not $k) { return "no control $a $b" }
        $dx, $dy = $c -split ','
        $point = ($k.x + [int]$dx), ($k.y + [int]$dy)
        Tool run_click.ps1 $f '-Window', $title, '-X', $point[0], '-Y', $point[1] | Out-Null; Start-Sleep -Milliseconds 900
      }
      'popup' { $dx, $dy = $a -split ','; $r = Tool run_click.ps1 $f '-Class', '^pbdw', '-X', $dx, '-Y', $dy; if ($r -notmatch '^clicked') { return "popup: $r" }; Start-Sleep -Milliseconds 900 }
      'type' { $r = Tool run_type.ps1 $f '-Window', $title, '-At', "$($point[0]),$($point[1])", '-Text', $a; if ($r -notmatch '^typed') { return "type: $r" }; Start-Sleep -Milliseconds 500 }
      'keys' { $r = Tool run_type.ps1 $f '-Window', $title, '-At', "$($point[0]),$($point[1])", '-Keys', $a; if ($r -notmatch '^typed') { return "keys: $r" }; Start-Sleep -Milliseconds 500 }
      'down' {
        $p = Get-App $f
        $class = if ($c) { $c } else { '^ComboBox$' }          # a drop-down column without arrow: ^pbdw\d*$
        $handle = Tool run_handle.ps1 $f '-Window', $title, '-Class', $class, '-Index', $a
        if (-not ($handle -as [long])) { return "no control $class $a" }
        foreach ($i in 1..([int]$b)) { [Combo]::PostMessage([IntPtr][long]$handle, 0x0100, [IntPtr]40, [IntPtr]1) | Out-Null; Start-Sleep -Milliseconds 300 }
      }
      'button' { Tool run_children.ps1 $f '-Window', $title, '-Click', $a | Out-Null; Start-Sleep -Seconds 2 }
      'wait' { Start-Sleep -Seconds ([int]$a) }
    }
  }
  return 'yes'
}
$n = 0
foreach ($line in (Get-Content $ItemsFile -Encoding utf8)) {
  $n++
  $item, $steps = $line -split '\|'
  if (-not $item -or $done[$item]) { continue }
  $name = '{0:D3}' -f $n
  $filled = @{}
  foreach ($side in @(@('old', $Old), @('new', $New))) {
    $f = $side[1]
    Restart-App $f
    Tool run_menu.ps1 $f '-Invoke', $item | Out-Null
    Start-Sleep -Seconds 5
    $filled[$side[0]] = 'no window'
    foreach ($round in 1..4) {
      if ((Tool run_children.ps1 $f '-Window', $title) -match '^window ') { $filled[$side[0]] = ''; break }
      Tool run_children.ps1 $f '-Class', '^FNWNS', '-Click', 'Ok' | Out-Null; Start-Sleep -Seconds 3   # a format box first
    }
    if ($filled[$side[0]] -eq '') {
      $keep = ($steps -split ';' | Where-Object { $_ -and $_ -ne 'button:Ok' }) -join ';'
      $filled[$side[0]] = Invoke-Steps $f $keep
      Tool run_shot.ps1 $f '-Out', "$Out\$name-$($side[0])-dialog" | Out-Null
      Tool run_children.ps1 $f '-Window', $title, '-Click', 'Ok' | Out-Null; Start-Sleep -Seconds 4
      if ((Tool run_children.ps1 $f '-Window', 'Waseela') -match '^window ') {     # "Value required for this item."
        $filled[$side[0]] += ' (a Waseela message box, closed with OK)'
        Tool run_children.ps1 $f '-Window', 'Waseela', '-Click', 'OK' | Out-Null; Start-Sleep -Seconds 3
      }
    }
    foreach ($round in 1..3) { Tool run_children.ps1 $f '-Class', '^FNWNS', '-Click', 'Ok' | Out-Null; Start-Sleep -Seconds 3 }
  }
  Start-Sleep -Seconds $Wait
  $seen = @{}; $main = @{}
  foreach ($side in @(@('old', $Old), @('new', $New))) {
    $lines = Tool run_shot.ps1 $side[1] '-Out', "$Out\$name-$($side[0])"
    $windows = foreach ($l in $lines) {
      if ($l -match "window \d+ class=(\S+) title='(.*)' rect=\S+ (\d+)x(\d+) (.*\.png)") {
        $cls = $Matches[1]; $caption = $Matches[2]; $png = $Matches[5]
        if ($cls -match '^FNWND') { $main[$side[0]] = $png; $caption -replace '^.*? - \[', '[' -replace '\d\d/\d\d/\d\d.*$', '' } else { $caption }
      }
    }
    $seen[$side[0]] = if ($windows) { @($windows) -join ' | ' } else { '(not running)' }
  }
  $diff = if ($main.old -and $main.new) { python "$t\png_compare.py" $main.old $main.new } else { 'no picture' }
  "$item`t$($filled.old)`t$($filled.new)`t$($seen.old)`t$($seen.new)`t$diff" | Add-Content $tsv -Encoding utf8
}
foreach ($f in $Old, $New) { $p = Get-App $f; if ($p) { $p | Stop-Process -Force -Confirm:$false } }
'argument reports finished'
