# Regenerate the source, import it, rebuild every library, link abuzar.exe and (optionally) refresh a run folder.
#   powershell -File re-tools\pb_build.ps1 -N 30 [-RunFolder pbtest\newrun -Database WaseelaParityNew] [-Slim]
# -Slim: the program without the unused objects of improve\remove-unreachable.txt, built in its own folder (pbsrc4, a
# copy of pbsrc2 the first time; importing deletes the left-out entries from the copied libraries).
param(
  [Parameter(Mandatory)][int]$N,
  [string]$RunFolder = '',
  [string]$Database = '',
  [switch]$Slim
)
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$py32 = 'C:\Tools\py32\python.exe'
$src = if ($Slim) { 'pbsrc4' } else { 'pbsrc2' }
$p = Join-Path $root $src
function Step([string]$name, [scriptblock]$run) {
  "== $name  $(Get-Date -Format HH:mm:ss)"
  & $run
  if ($LASTEXITCODE) { "FAILED: $name (exit $LASTEXITCODE)"; exit 1 }
}
if ($Slim) {
  if (-not (Test-Path $p)) {
    Step 'copy libraries' {
      robocopy (Join-Path $root 'pbsrc2') $p /E /XD ws_objects /XF *.json *.jsonl *.log *.pbd *.exe /NFL /NDL /NJH /NJS | Out-Null
      if ($LASTEXITCODE -lt 8) { $global:LASTEXITCODE = 0 }
      Copy-Item (Join-Path $root 'pbsrc2\imported.json') $p
    }
  }
  if (Test-Path "$p\ws_objects") { Remove-Item -Recurse -Force -Confirm:$false "$p\ws_objects" }
  $env:PB_REMOVE_UNREACHABLE = '1'
} else { Remove-Item Env:PB_REMOVE_UNREACHABLE -ErrorAction SilentlyContinue }
Step 'source'  { python -I re-tools\pbsrc_export.py . $src improve | Select-Object -Last 6 }
Step 'import'  { & $py32 -I re-tools\orca_build.py importeach "$p\abuzar.pbt" "$p\import-$N.json" "$p\ws_objects" | Select-Object -Last 4 }
Step 'rebuild' { & $py32 -I re-tools\orca_build.py rebuild "$p\abuzar.pbt" "$p\rebuild-$N.json" full | Select-Object -Last 4 }
Step 'errors'  { python -I re-tools\compile_errors.py "$src\rebuild-$N.json" | Select-Object -First 20 }
Step 'link'    { & $py32 -I re-tools\orca_build.py exe "$p\abuzar.pbt" "$p\exe-$N.json" "$p\abuzar.exe" | Select-Object -Last 4 }
if ($RunFolder) {
  $full = Join-Path $root $RunFolder
  $running = Get-Process abuzar -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith("$full\", [StringComparison]::OrdinalIgnoreCase) }
  if ($running) { $running | Stop-Process -Force -Confirm:$false; $running | Wait-Process -Timeout 30 }
  Step 'run folder' { python -I re-tools\pb_runfolder.py $src deploy\Application $RunFolder --db $Database }
}
"== done  $(Get-Date -Format HH:mm:ss)"
