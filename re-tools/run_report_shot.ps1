# Opens a report from the menu of the program started from -Folder, confirms the format box and the argument window with
# Ok (defaults, whichever comes first), waits, and saves a picture of the main window.  The program must be running and logged in.
#   powershell -File run_report_shot.ps1 -Folder <run folder> -Item "Reports/Daily Reports/Sale/Sale detail" -Out <png without extension>
param([string]$Folder, [string]$Item, [string]$Out, [int]$Wait = 25)
$t = Split-Path -Parent $MyInvocation.MyCommand.Path
& powershell -NoProfile -ExecutionPolicy Bypass -File "$t\run_menu.ps1" -Folder $Folder -Invoke $Item
# argument windows and format boxes (response windows, whatever their title) are answered with Ok, in any order; message
# boxes are left open so that an error stays in the picture
foreach ($round in 1..6) {
  Start-Sleep -Seconds 4
  & powershell -NoProfile -ExecutionPolicy Bypass -File "$t\run_children.ps1" -Folder $Folder -Class '^FNWNS' -Click 'Ok' | Out-Null
}
Start-Sleep -Seconds $Wait
& powershell -NoProfile -ExecutionPolicy Bypass -File "$t\run_shot.ps1" -Folder $Folder -Out $Out
