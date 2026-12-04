# Installs, updates and rolls back the application on one PC.  Shipped as install.ps1 in the release folder.
#
#   install or update:  powershell -ExecutionPolicy Bypass -File install.ps1 -Target C:\Waseela [-Settings <folder>]
#   back one version:   powershell -ExecutionPolicy Bypass -File C:\Waseela\current\install.ps1 -Target C:\Waseela -Rollback
#   what is installed:  ... -Target C:\Waseela -Status
#
# Layout: <Target>\versions\<version>\ holds one complete version each, <Target>\current is a directory junction to the
# active one (shortcuts point there).  The package is verified against MANIFEST.sha256 before and after copying.  Site
# files go with the switch in both directions: mgmtcomp.pbd, serviceheads.pbd, every file the site or the program
# created, and changed files that are not program code.  -Settings is a folder with the site's mgmtcomp.pbd (and
# serviceheads.pbd, dblogin.txt): required for the first installation, optional later.  The database is never touched.
param(
  [Parameter(Mandatory)][string]$Target,
  [string]$Package = '',
  [string]$Settings = '',
  [switch]$Rollback,
  [switch]$Status,
  [int]$Keep = 3,
  [switch]$NoShortcut
)
$ErrorActionPreference = 'Stop'
$siteNames = 'mgmtcomp.pbd', 'serviceheads.pbd', 'dblogin.txt'
$programExtensions = '.exe', '.dll', '.pbd', '.pbx', '.ocx', '.flt'

function Stop-Install([string]$why) { Write-Output "NOT DONE: $why"; exit 1 }
function Get-Relative([string]$root, [string]$path) { $path.Substring($root.TrimEnd('\').Length + 1) }
function Read-Manifest([string]$folder) {
  $m = @{}
  $file = Join-Path $folder 'MANIFEST.sha256'
  if (Test-Path -LiteralPath $file) {
    foreach ($line in (Get-Content -LiteralPath $file -Encoding UTF8)) {
      if ($line -match '^([0-9a-f]{64})  (.+)$') { $m[$Matches[2].Replace('/', '\')] = $Matches[1] }
    }
  }
  return $m
}
function Get-Hash([string]$file) { (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant() }
function Test-Package([string]$folder) {
  $m = Read-Manifest $folder
  if (-not $m.Count) { return "no MANIFEST.sha256 in $folder" }
  if (-not $m['abuzar.exe']) { return 'the manifest does not list abuzar.exe' }
  foreach ($name in $m.Keys) {
    if ($name -match '(^|\\)\.\.(\\|$)' -or [IO.Path]::IsPathRooted($name)) { return "unsafe path in the manifest: $name" }
    $file = Join-Path $folder $name
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return "missing file: $name" }
    if ((Get-Hash $file) -ne $m[$name]) { return "damaged or changed file: $name" }
  }
  return ''
}
function Get-Version([string]$folder) {
  $line = Get-Content -LiteralPath (Join-Path $folder 'VERSION.txt') -Encoding UTF8 | Where-Object { $_ -match '^version (\S+)$' } | Select-Object -First 1
  if ($line -and $line -match '^version ([A-Za-z0-9._-]+)$') { return $Matches[1] }
  return ''
}
function Get-Current {
  if (-not (Test-Path -LiteralPath $current)) { return '' }
  $item = Get-Item -LiteralPath $current -Force
  if ($item.LinkType -ne 'Junction') { Stop-Install "$current exists and is not a junction made by this installer" }
  return Split-Path -Leaf ([string]($item.Target | Select-Object -First 1))
}
function Test-Running {
  $prefix = $Target.TrimEnd('\') + '\'
  @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
    $path = $null
    try { $path = $_.Path } catch { $path = $null }
    -not [string]::IsNullOrEmpty($path) -and $path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)
  })
}
# copies what belongs to the site from one version folder into another
function Copy-SiteFiles([string]$from, [string]$to) {
  $old = Read-Manifest $from
  foreach ($file in (Get-ChildItem -LiteralPath $from -Recurse -File -Force)) {
    $name = Get-Relative $from $file.FullName
    if ($name -in 'MANIFEST.sha256', 'VERSION.txt', 'install.ps1') { continue }
    $site = ($name -in $siteNames) -or (-not $old.ContainsKey($name)) -or
            (($file.Extension -notin $programExtensions) -and ((Get-Hash $file.FullName) -ne $old[$name]))
    if (-not $site) { continue }
    $dest = Join-Path $to $name
    New-Item -ItemType Directory -Force (Split-Path -Parent $dest) | Out-Null
    if (Test-Path -LiteralPath $dest) { (Get-Item -LiteralPath $dest -Force).IsReadOnly = $false }
    Copy-Item -LiteralPath $file.FullName -Destination $dest -Force
    Write-Output "  site file kept: $name"
  }
}
function Switch-Current([string]$version) {
  $dest = Join-Path $versions $version
  $previous = Get-Current
  if ($previous) { [IO.Directory]::Delete($current, $false) }      # removes the junction only, never its target
  try { New-Item -ItemType Junction -Path $current -Target $dest | Out-Null }
  catch {
    if ($previous) { New-Item -ItemType Junction -Path $current -Target (Join-Path $versions $previous) | Out-Null }
    throw
  }
}
function Add-History([string]$action, [string]$version) {
  Add-Content -LiteralPath $history -Value ("{0}`t{1}`t{2}" -f (Get-Date -Format 's'), $action, $version) -Encoding UTF8
}
# the versions that were active, oldest first, with rolled-back ones taken off again
function Get-Chain {
  $chain = New-Object System.Collections.Generic.List[string]
  if (Test-Path -LiteralPath $history) {
    foreach ($line in (Get-Content -LiteralPath $history -Encoding UTF8)) {
      $null, $action, $version = $line -split "`t"
      if ($action -eq 'rollback') { while ($chain.Count -and $chain[$chain.Count - 1] -ne $version) { $chain.RemoveAt($chain.Count - 1) } }
      else { $chain.Add($version) }
    }
  }
  return , $chain
}

if (-not [IO.Path]::IsPathRooted($Target)) { Stop-Install '-Target must be a full path' }
$Target = [IO.Path]::GetFullPath($Target).TrimEnd('\')
if ($Target.Length -le 3 -or $Target -eq $env:USERPROFILE -or $Target -eq $env:SystemRoot) { Stop-Install "unsuitable target folder: $Target" }
$versions = Join-Path $Target 'versions'
$current = Join-Path $Target 'current'
$history = Join-Path $Target 'history.txt'

if ($Status) {
  "target:  $Target"
  "current: $(if (Get-Current) { Get-Current } else { '(nothing installed)' })"
  if (Test-Path -LiteralPath $versions) { 'installed versions:'; Get-ChildItem -LiteralPath $versions -Directory | ForEach-Object { "  $($_.Name)" } }
  if (Test-Path -LiteralPath $history) { 'history:'; Get-Content -LiteralPath $history -Tail 10 | ForEach-Object { "  $_" } }
  exit 0
}

$running = Test-Running
if ($running.Count) { Stop-Install "the program is running from $Target (close it on this PC first)" }
$now = Get-Current

if ($Rollback) {
  if (-not $now) { Stop-Install 'nothing is installed' }
  $chain = Get-Chain
  $back = ''
  for ($i = $chain.Count - 1; $i -ge 0; $i--) {
    if ($chain[$i] -ne $now -and (Test-Path -LiteralPath (Join-Path $versions "$($chain[$i])\abuzar.exe"))) { $back = $chain[$i]; break }
  }
  if (-not $back) { Stop-Install 'there is no earlier version to go back to' }
  "rolling back from $now to $back"
  Copy-SiteFiles (Join-Path $versions $now) (Join-Path $versions $back)
  Switch-Current $back
  Add-History 'rollback' $back
  "done: $back is active"
  exit 0
}

# the package is the folder of this script; $PSScriptRoot is empty in a parameter default on some PowerShell hosts
if (-not $Package) { $Package = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path } }
$Package = (Resolve-Path -LiteralPath $Package).Path.TrimEnd('\')
$problem = Test-Package $Package
if ($problem) { Stop-Install "the release folder failed verification: $problem" }
$version = Get-Version $Package
if (-not $version) { Stop-Install 'VERSION.txt names no version' }
if ($version -eq $now -and -not $Settings) { Stop-Install "version $version is already active" }
if ($Settings) {
  if (-not (Test-Path -LiteralPath (Join-Path $Settings 'mgmtcomp.pbd'))) { Stop-Install "-Settings has no mgmtcomp.pbd: $Settings" }
} elseif (-not $now -and -not (Test-Path -LiteralPath (Join-Path $Package 'mgmtcomp.pbd'))) {
  Stop-Install 'first installation: give -Settings <folder with the site''s mgmtcomp.pbd> (the program reaches no database without it)'
}

$dest = Join-Path $versions $version
New-Item -ItemType Directory -Force $versions | Out-Null
if (Test-Path -LiteralPath $dest) {
  if ((Get-Hash (Join-Path $dest 'MANIFEST.sha256')) -ne (Get-Hash (Join-Path $Package 'MANIFEST.sha256'))) {
    Stop-Install "$dest already holds a different build with the same version number"
  }
} else {
  $work = "$dest.incomplete"
  if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
  "copying version $version"
  New-Item -ItemType Directory $work | Out-Null
  $manifest = Read-Manifest $Package
  foreach ($name in @($manifest.Keys) + 'MANIFEST.sha256') {
    $to = Join-Path $work $name
    New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
    Copy-Item -LiteralPath (Join-Path $Package $name) -Destination $to
  }
  $problem = Test-Package $work
  if ($problem) { Stop-Install "the copy failed verification: $problem" }
  Rename-Item -LiteralPath $work -NewName $version
}
if ($now -and $now -ne $version) { Copy-SiteFiles (Join-Path $versions $now) $dest }
if ($Settings) {
  foreach ($name in $siteNames) {
    $file = Join-Path $Settings $name
    if (Test-Path -LiteralPath $file) {
      $to = Join-Path $dest $name
      if (Test-Path -LiteralPath $to) { (Get-Item -LiteralPath $to -Force).IsReadOnly = $false }
      Copy-Item -LiteralPath $file -Destination $to -Force
      "  settings file: $name"
    }
  }
}
if ($now -ne $version) { Switch-Current $version; Add-History 'install' $version }
if (-not $NoShortcut) {
  $shell = New-Object -ComObject WScript.Shell
  $link = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Waseela.lnk'))
  $link.TargetPath = Join-Path $current 'abuzar.exe'
  $link.WorkingDirectory = $current
  $link.Save()
  '  desktop shortcut: Waseela'
}
# old versions beyond -Keep are removed; the active one and the one before it always stay
$chain = Get-Chain
$wanted = @($chain | Select-Object -Unique)
$stay = @(Get-Current) + @($wanted | Select-Object -Last ([math]::Max($Keep, 2)))
foreach ($dir in (Get-ChildItem -LiteralPath $versions -Directory | Where-Object { $_.Name -in $wanted -and $_.Name -notin $stay })) {
  Get-ChildItem -LiteralPath $dir.FullName -Recurse -File -Force | ForEach-Object { $_.IsReadOnly = $false }
  Remove-Item -LiteralPath $dir.FullName -Recurse -Force
  "  removed old version $($dir.Name)"
}
"done: $version is active in $current"
