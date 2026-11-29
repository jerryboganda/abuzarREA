# Opens the same reports (default arguments) in the classic and the rebuilt program and compares the pictures of the
# main window below the title bar.  Both programs must be running and logged in on twin test copies.
#   powershell -File re-tools\parity_reports.ps1 [-Items "Reports/...;Reports/..."]
param(
  [string]$Old = 'C:\Projects\Abuzar\pbtest\oldrun',
  [string]$New = 'C:\Projects\Abuzar\pbtest\newrun',
  [string]$Out = 'C:\Projects\Abuzar\pbtest\reports',
  [string[]]$Items = @(
    'Reports/Daily Reports/Purchase/Purchase detail',
    'Reports/Daily Reports/Purchase/Purchase summary',
    'Reports/Daily Reports/Sale/Sale summary',
    'Reports/Daily Reports/Adjustment/Adjustment Detail',
    'Reports/Stock Reports/Stock In hand/Manufacturer wise',
    'Reports/Stock Reports/Expiry Report',
    'Reports/Stock Reports/Reorder Level Report',
    'Reports/Stock Reports/Item Activity')
)
$t = $PSScriptRoot
$Items = $Items -split ';' | Where-Object { $_ }          # -File passes a list as one string
New-Item -ItemType Directory -Force $Out | Out-Null
$i = 0
foreach ($item in $Items) {
  $i++
  $name = "{0:D2}-{1}" -f $i, (($item -split '/')[-1] -replace '[^\w]+', '_')
  foreach ($side in @(@('old', $Old), @('new', $New))) {
    Remove-Item "$Out\$name-$($side[0])-*.png" -ErrorAction SilentlyContinue
    powershell -NoProfile -ExecutionPolicy Bypass -File "$t\run_closetop.ps1" -Folder $side[1] -Sheets | Out-Null
    Start-Sleep -Seconds 2
    powershell -NoProfile -ExecutionPolicy Bypass -File "$t\run_report_shot.ps1" -Folder $side[1] -Item $item -Out "$Out\$name-$($side[0])" -Wait 15 | Out-Null
  }
  $a = @(Get-ChildItem "$Out\$name-old-*.png" | Sort-Object Name); $b = @(Get-ChildItem "$Out\$name-new-*.png" | Sort-Object Name)
  "== $item  (windows: $($a.Count) / $($b.Count))"
  if ($a.Count -eq $b.Count) {
    for ($k = 0; $k -lt $a.Count; $k++) { powershell -NoProfile -ExecutionPolicy Bypass -File "$t\png_diff.ps1" -A $a[$k].FullName -B $b[$k].FullName -Top 60 }
  }
}
