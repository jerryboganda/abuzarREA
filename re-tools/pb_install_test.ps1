# Tests the installer (pb_install.ps1, shipped as install.ps1) end to end in a scratch folder, with real program starts:
#   first install of an older package, start + login, update to a newer package, start + login, rollback, start + login,
#   refusals (program running, damaged package, wrong target), site files kept in both directions.
# Test copy only: the site files are copied from -Settings (a test copy's mgmtcomp.pbd / serviceheads.pbd, never the shop's).
#   powershell -File re-tools\pb_install_test.ps1 -Old pbtest\release\waseela-2026.11.29-b34 -New pbtest\release\waseela-2026.12.04-b35 `
#       -Settings pbtest\site-settings -Target C:\Projects\Abuzar\pbtest\install-test
param(
  [Parameter(Mandatory)][string]$Old,
  [Parameter(Mandatory)][string]$New,
  [Parameter(Mandatory)][string]$Settings,
  [Parameter(Mandatory)][string]$Target,
  [string]$Scratch = ''
)
$ErrorActionPreference = 'Stop'
$tools = $PSScriptRoot
$Old = (Resolve-Path $Old).Path; $New = (Resolve-Path $New).Path; $Settings = (Resolve-Path $Settings).Path
$Target = [IO.Path]::GetFullPath($Target).TrimEnd('\')
if ($Target.Length -lt 12 -or $Target -notmatch 'install-test') { throw "refusing to use ${Target}: the folder name must contain 'install-test'" }
if (Test-Path -LiteralPath $Target) { cmd /c rmdir "$Target\current" 2>$null | Out-Null; Remove-Item -Recurse -Force -Confirm:$false -LiteralPath $Target }
$pass = 0; $fail = 0
function Check([string]$name, [bool]$ok, [string]$detail = '') {
  if ($ok) { $script:pass++; "PASS  $name" } else { $script:fail++; "FAIL  $name  $detail" }
}
function Version([string]$folder) { ((Get-Content (Join-Path $folder 'VERSION.txt') | Where-Object { $_ -match '^version ' } | Select-Object -First 1) -replace '^version ', '') }
$oldVer = Version $Old; $newVer = Version $New
function Install([string]$package, [string[]]$more) {
  # the installer of the NEWER package does the work, also for the older package (the b34 copy has the null-process bug fixed later)
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $New 'install.ps1') -Package $package -Target $Target -NoShortcut @more 2>&1 | Out-String
  [pscustomobject]@{ Code = $LASTEXITCODE; Text = $out }
}
function Current { $i = Get-Item -LiteralPath (Join-Path $Target 'current') -Force -ErrorAction SilentlyContinue; if ($i) { Split-Path -Leaf ([string]($i.Target | Select-Object -First 1)) } else { '' } }
function Hash([string]$f) { if (Test-Path -LiteralPath $f) { (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash } else { '' } }
function Get-App { @(Get-Process abuzar -ErrorAction SilentlyContinue | Where-Object { try { $_.Path -and $_.Path.StartsWith($Target + '\', [StringComparison]::OrdinalIgnoreCase) } catch { $false } }) }
function Stop-App { $p = Get-App; if ($p) { $p | Stop-Process -Force -Confirm:$false; $p | Wait-Process -Timeout 30 } }
function Tool([string]$script, [string]$folder, [string[]]$rest) { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $tools $script) -Folder $folder @rest }
# starts the program from <Target>\current, logs in, and reports whether the main frame opened with its menu
function Start-AndLogin([string]$label) {
  Stop-App
  $dir = Join-Path $Target 'current'
  Start-Process (Join-Path $dir 'abuzar.exe') -WorkingDirectory $dir
  Start-Sleep -Seconds 6
  $p = Get-App | Select-Object -First 1
  if (-not $p) { Check "${label}: the program started from current" $false; return }
  $folder = Split-Path -Parent $p.Path
  Tool run_children.ps1 $folder '-Window', 'Warning', '-Click', 'Yes' | Out-Null; Start-Sleep -Seconds 3
  foreach ($try in 1..3) {
    Tool run_login.ps1 $folder | Out-Null; Start-Sleep -Seconds 14
    if (-not ((Tool run_children.ps1 $folder '-Window', 'Login') -match '^window ')) { break }
    Stop-App; Start-Process (Join-Path $dir 'abuzar.exe') -WorkingDirectory $dir; Start-Sleep -Seconds 6
    $p = Get-App | Select-Object -First 1; if ($p) { $folder = Split-Path -Parent $p.Path }
  }
  $menu = @(Tool run_menu.ps1 $folder '-List')
  $login = (Tool run_children.ps1 $folder '-Window', 'Login') -match '^window '
  Check "${label}: login accepted, main frame with its menu opened ($($menu.Count) menu lines)" (($menu.Count -gt 150) -and -not $login)
  Check "${label}: no errors.log written" (-not (Test-Path (Join-Path $Target 'current\errors.log')))
  Stop-App
}

# 1. first install
$r = Install $Old @('-Settings', $Settings)
Check "first install of $oldVer" (($r.Code -eq 0) -and ((Current) -eq $oldVer)) $r.Text
foreach ($n in 'mgmtcomp.pbd', 'serviceheads.pbd') {
  Check "site file $n installed from the settings folder" ((Hash (Join-Path $Target "current\$n")) -eq (Hash (Join-Path $Settings $n)))
}
$r = Install $Old @('-Settings', $Settings)
Check 'installing the same version again is refused or harmless' ($r.Code -in 0, 1) $r.Text
Start-AndLogin "installed $oldVer"
# the site creates a file and edits a non-program file
Set-Content (Join-Path $Target 'current\site-note.txt') 'created by the site' -Encoding ASCII
$siteHash = Hash (Join-Path $Target 'current\mgmtcomp.pbd')

# 2. refusals
$p = Start-Process (Join-Path $Target 'current\abuzar.exe') -WorkingDirectory (Join-Path $Target 'current') -PassThru; Start-Sleep -Seconds 4
$r = Install $New @()
Check 'update refused while the program runs' (($r.Code -ne 0) -and ($r.Text -match 'NOT DONE') -and ((Current) -eq $oldVer)) $r.Text
Stop-App
$bad = Join-Path (Split-Path -Parent $Target) 'install-test-damaged'
if (Test-Path $bad) { Remove-Item -Recurse -Force -Confirm:$false $bad }
Copy-Item -Recurse -LiteralPath $New -Destination $bad
$victim = Get-ChildItem -LiteralPath $bad -Filter '*.pbd' | Select-Object -First 1
[IO.File]::AppendAllText($victim.FullName, 'x')
$r = Install $bad @()
Check 'a damaged package is refused and the installed version stays' (($r.Code -ne 0) -and ((Current) -eq $oldVer)) $r.Text
Remove-Item -Recurse -Force -Confirm:$false $bad

# 3. update to the newer package
$r = Install $New @()
Check "update to $newVer" (($r.Code -eq 0) -and ((Current) -eq $newVer)) $r.Text
Check 'both versions are kept' ((Test-Path (Join-Path $Target "versions\$oldVer\abuzar.exe")) -and (Test-Path (Join-Path $Target "versions\$newVer\abuzar.exe")))
Check 'update keeps the site settings file' ((Hash (Join-Path $Target 'current\mgmtcomp.pbd')) -eq $siteHash)
Check 'update keeps the site-created file' ((Get-Content (Join-Path $Target 'current\site-note.txt') -ErrorAction SilentlyContinue) -eq 'created by the site')
Check 'the program files are the new ones' ((Hash (Join-Path $Target 'current\abuzar.exe')) -eq (Hash (Join-Path $New 'abuzar.exe')))
Start-AndLogin "updated $newVer"
Add-Content (Join-Path $Target 'current\site-note.txt') 'edited after the update' -Encoding ASCII

# 4. rollback
$r = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Target 'current\install.ps1') -Target $Target -Rollback 2>&1 | Out-String
Check "rollback to $oldVer" (($LASTEXITCODE -eq 0) -and ((Current) -eq $oldVer)) $r
Check 'rollback keeps the site settings file' ((Hash (Join-Path $Target 'current\mgmtcomp.pbd')) -eq $siteHash)
Check 'rollback carries the later site edit back' ((Get-Content (Join-Path $Target 'current\site-note.txt') -ErrorAction SilentlyContinue) -contains 'edited after the update')
Check 'the program files are the old ones again' ((Hash (Join-Path $Target 'current\abuzar.exe')) -eq (Hash (Join-Path $Old 'abuzar.exe')))
Start-AndLogin "rolled back $oldVer"
$r = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Target 'current\install.ps1') -Target $Target -Status 2>&1 | Out-String
Check 'status shows the current version and the history' (($r -match [regex]::Escape($oldVer)) -and ($r -match 'history'))

"RESULT: $pass passed, $fail failed"
if ($fail) { exit 1 }
