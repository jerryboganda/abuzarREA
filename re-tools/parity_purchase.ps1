# Enters the same pack purchase (one item, quantity 3, price, discount) in the program started from -Folder, by window
# messages, and stops before saving.  Test copies only.  Positions are pixels of the maximised window on a 1920x1080
# screen (run_shot.ps1 pictures).
#   powershell -File re-tools\parity_purchase.ps1 -Folder C:\Projects\Abuzar\pbtest\oldrun
param([Parameter(Mandatory)][string]$Folder)
$tools = $PSScriptRoot
function Tool([string]$script, [string[]]$rest) { powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\$script" -Folder $Folder @rest }
function Send-Click([int]$x, [int]$y) { Tool run_click.ps1 '-X', $x, '-Y', $y; Start-Sleep -Milliseconds 900 }
function Send-Text([string]$text, [string]$keys = '') {
  $rest = @()
  if ($text) { $rest += '-Text', $text }
  if ($keys) { $rest += '-Keys', $keys }
  Tool run_type.ps1 $rest
  Start-Sleep -Milliseconds 900
}
Tool run_menu.ps1 '-Invoke', 'Purchase/Purchases'; Start-Sleep -Seconds 6
Send-Click 360 144; Send-Text '' 'Enter'; Start-Sleep -Seconds 2          # supplier: the default one
Send-Text 'PARITY1' 'Enter'                                           # supplier invoice number
Send-Click 157 317; Send-Text '3 WAY' 'Enter'; Start-Sleep -Seconds 3      # item
Send-Click 590 317; Send-Text '3'                                          # quantity
Send-Click 710 317; Send-Text '41.5'                                       # purchase price
Send-Click 770 317; Send-Text '2'                                          # discount %
Send-Click 299 317; Send-Text 'PB1'                                        # batch
Send-Click 590 317
