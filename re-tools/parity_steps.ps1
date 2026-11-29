# Replays one data-entry scenario in the program started from -Folder, by window messages.  Run it once per program of
# the twin test copies and compare the two databases afterwards (db_compare.sql).  Positions are pixels of the pictures
# run_shot.ps1 saves (maximised main window on a 1920x1080 screen).  -StepsFile: one step per line, # comments:
#   menu:<menu path>     click:<x>,<y>      type:<text>      keys:<Enter,Tab,...>     wait:<seconds>
#   popup:<x>,<y>  (click inside an open drop-down list)
#   dialog:<window title>:<button caption>  (press a button of a message box)         shot:<name>
#   dclick:<title>:<x>,<y>   dtype:<title>:<text>   dkeys:<title>:<keys>   (inside a dialog of the program)
#   secret:<title>:<file>    (type the file's text, which is never printed: a test user's password)
param(
  [Parameter(Mandatory)][string]$Folder,
  [Parameter(Mandatory)][string]$StepsFile,
  [string]$Out = ''
)
$t = $PSScriptRoot
function Tool([string]$script, [string[]]$rest) { powershell -NoProfile -ExecutionPolicy Bypass -File "$t\$script" -Folder $Folder @rest }
if (-not $Out) { $Out = Join-Path $Folder 'steps' }
New-Item -ItemType Directory -Force $Out | Out-Null
foreach ($line in (Get-Content $StepsFile -Encoding utf8)) {
  if (-not $line.Trim() -or $line.StartsWith('#')) { continue }
  $verb, $rest = $line -split ':', 2
  switch ($verb) {
    'menu' { Tool run_menu.ps1 '-Invoke', $rest; Start-Sleep -Seconds 6 }
    'click' { $x, $y = $rest -split ','; Tool run_click.ps1 '-X', $x, '-Y', $y; Start-Sleep -Milliseconds 900 }
    'popup' { $x, $y = $rest -split ','; Tool run_click.ps1 '-Class', '^pbdw', '-X', $x, '-Y', $y; Start-Sleep -Milliseconds 900 }
    'type' { Tool run_type.ps1 '-Text', $rest; Start-Sleep -Milliseconds 900 }
    'keys' { Tool run_type.ps1 '-Keys', $rest; Start-Sleep -Milliseconds 900 }
    'wait' { Start-Sleep -Seconds ([int]$rest) }
    'dialog' { $title, $button = $rest -split ':', 2; Tool run_children.ps1 '-Window', $title, '-Click', $button; Start-Sleep -Seconds 2 }
    'dclick' { $title, $at = $rest -split ':', 2; $x, $y = $at -split ','; Tool run_click.ps1 '-Window', $title, '-X', $x, '-Y', $y; Start-Sleep -Milliseconds 900 }
    'dtype' { $title, $text = $rest -split ':', 2; Tool run_type.ps1 '-Window', $title, '-Text', $text; Start-Sleep -Milliseconds 900 }
    'dkeys' { $title, $keys = $rest -split ':', 2; Tool run_type.ps1 '-Window', $title, '-Keys', $keys; Start-Sleep -Milliseconds 900 }
    'secret' { $title, $file = $rest -split ':', 2; Tool run_type.ps1 '-Window', $title, '-Text', ((Get-Content $file -Raw).Trim()) | Out-Null; 'typed the secret'; Start-Sleep -Milliseconds 900 }
    'shot' { Tool run_shot.ps1 '-Out', (Join-Path $Out $rest) }
    default { "unknown step: $line" }
  }
}
