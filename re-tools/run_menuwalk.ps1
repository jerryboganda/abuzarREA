# Opens every item of the main menu of the program started from -Folder, the way a user does, and closes again what
# it opened: message boxes are answered Cancel / No / OK (never Yes), dialogs and sheets get WM_CLOSE.  A run-time error
# shows as new lines in <Folder>\errors.log (the application's systemerror event).  Never touches another process.
#   powershell -File run_menuwalk.ps1 [-Folder C:\Projects\Abuzar\pbrun] [-Out C:\Projects\Abuzar\pbtest\menuwalk.tsv]
param(
  [string]$Folder = 'C:\Projects\Abuzar\pbrun',
  [string]$Out = 'C:\Projects\Abuzar\pbtest\menuwalk.tsv',
  [int]$Settle = 6,
  [string]$Record = '',
  [string]$Layout = '',          # folder: for every item, each window and control it shows (compare with layout_compare.py)
  [switch]$PreferCancel,
  [string[]]$Skip = @('File/Exit', 'File/Change User', 'Window/')
)
Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class Walk {
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern IntPtr GetParent(IntPtr hWnd);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern IntPtr GetMenu(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern IntPtr GetSubMenu(IntPtr hMenu, int pos);
  [DllImport("user32.dll")] public static extern int GetMenuItemCount(IntPtr hMenu);
  [DllImport("user32.dll")] public static extern uint GetMenuItemID(IntPtr hMenu, int pos);
  [DllImport("user32.dll")] public static extern uint GetMenuState(IntPtr hMenu, uint id, uint flags);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetMenuString(IntPtr hMenu, uint id, StringBuilder s, int n, uint flags);
  public static List<IntPtr> Top(uint pid) {
    var res = new List<IntPtr>();
    EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) res.Add(h); return true; }, IntPtr.Zero);
    return res;
  }
  public static List<IntPtr> Kids(IntPtr parent) {
    var res = new List<IntPtr>();
    EnumChildWindows(parent, (h, l) => { res.Add(h); return true; }, IntPtr.Zero);
    return res;
  }
  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr hWnd, int index);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
  public struct RECT { public int Left, Top, Right, Bottom; }
  // one line per window: depth, class, caption (never the text of an edit box), position in the parent, size, style bits
  public static void Tree(IntPtr h, IntPtr parent, int depth, List<string> res) {
    var r = new RECT(); GetWindowRect(h, out r);
    var pr = new RECT(); if (parent != IntPtr.Zero) GetWindowRect(parent, out pr);
    string cls = Class(h);
    string text = cls.IndexOf("Edit", StringComparison.OrdinalIgnoreCase) >= 0 ? "" : Text(h);
    res.Add(string.Join("\t", new string[] { depth.ToString(), cls, text.Replace("\t", " ").Replace("\r", " ").Replace("\n", " "),
      (r.Left - pr.Left).ToString(), (r.Top - pr.Top).ToString(), (r.Right - r.Left).ToString(), (r.Bottom - r.Top).ToString(),
      ((uint)GetWindowLong(h, -16)).ToString("X8"), ((uint)GetWindowLong(h, -20)).ToString("X8") }));
    if (depth > 10) return;
    foreach (var k in Kids(h)) if (GetParent(k) == h) Tree(k, h, depth + 1, res);
  }
  public static string Text(IntPtr h) { var s = new StringBuilder(300); GetWindowText(h, s, 300); return s.ToString(); }
  public static string Class(IntPtr h) { var s = new StringBuilder(100); GetClassName(h, s, 100); return s.ToString(); }
  public static void Items(IntPtr m, string path, List<string[]> res) {
    int n = GetMenuItemCount(m);
    for (int i = 0; i < n; i++) {
      var s = new StringBuilder(200); GetMenuString(m, (uint)i, s, 200, 0x400);
      string t = s.ToString().Replace("&", ""); int tab = t.IndexOf('\t'); if (tab >= 0) t = t.Substring(0, tab); t = t.Trim();
      if (t.Length == 0) continue;
      uint st = GetMenuState(m, (uint)i, 0x400);
      IntPtr sub = GetSubMenu(m, i);
      string p = path.Length > 0 ? path + "/" + t : t;
      if (sub != IntPtr.Zero) Items(sub, p, res);
      else res.Add(new string[] { p, GetMenuItemID(m, i).ToString(), ((st & 3) != 0) ? "grayed" : "" });
    }
  }
}
"@
$full = (Resolve-Path $Folder).Path.TrimEnd('\')
$log = Join-Path $Folder 'errors.log'
function Get-App { Get-Process abuzar -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($full, [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1 }
function Lines { if (Test-Path $log) { @(Get-Content $log).Count } else { 0 } }
function Clear-Popups($p, $frame) {
  # one round: answer message boxes, close other top-level windows of the process.  Returns how many it touched.
  $n = 0
  foreach ($w in [Walk]::Top([uint32]$p.Id)) {
    if ($w -eq $frame) { continue }
    $cls = [Walk]::Class($w)
    if ($cls -eq '#32770') {
      $btn = $null
      foreach ($want in 'No', 'Cancel', 'OK', 'Close', 'Abort', 'Ignore') {
        $btn = [Walk]::Kids($w) | Where-Object { [Walk]::Class($_) -eq 'Button' -and (([Walk]::Text($_) -replace '&','') -eq $want) } | Select-Object -First 1
        if ($btn) { break }
      }
      $msg = ([Walk]::Kids($w) | Where-Object { [Walk]::Class($_) -eq 'Static' } | ForEach-Object { [Walk]::Text($_) } | Where-Object { $_ }) -join ' '
      $script:seen += "[$([Walk]::Text($w))] $msg -> $(if ($btn) { [Walk]::Text($btn) } else { 'close' })"
      if ($btn) { [Walk]::PostMessage($btn, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null } else { [Walk]::PostMessage($w, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null }
    } else {
      # -PreferCancel: press the window's Cancel button when it has one (the classic program stops with an error when a
      # report argument window is closed with X)
      $cancel = $null
      if ($PreferCancel) { $cancel = [Walk]::Kids($w) | Where-Object { [Walk]::Class($_) -eq 'Button' -and (([Walk]::Text($_) -replace '&','') -eq 'Cancel') } | Select-Object -First 1 }
      if ($cancel) {
        $script:seen += "[window $([Walk]::Text($w))] -> Cancel"
        [Walk]::PostMessage($cancel, 0x00F5, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
      } else {
        $script:seen += "[window $([Walk]::Text($w))] -> close"
        [Walk]::PostMessage($w, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
      }
    }
    $n++
  }
  return $n
}
function Close-Sheets($frame) {
  $mdi = [Walk]::Kids($frame) | Where-Object { [Walk]::Class($_) -eq 'MDIClient' } | Select-Object -First 1
  if (-not $mdi) { return 0 }
  $sheets = [Walk]::Kids($mdi) | Where-Object { [Walk]::GetParent($_) -eq $mdi }
  foreach ($s in $sheets) { [Walk]::PostMessage($s, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null }
  return @($sheets).Count
}

function Start-App {
  # (re)start the program from -Folder and log in; returns the process
  Get-App | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 2
  Start-Process -FilePath (Join-Path $Folder 'abuzar.exe') -WorkingDirectory $Folder
  for ($i = 0; $i -lt 20; $i++) {
    Start-Sleep -Seconds 3
    $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'run_login.ps1') -Folder $Folder 2>&1
    if ($o -match 'login sent') { break }
  }
  for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Seconds 3
    $q = Get-App
    if ($q -and $q.MainWindowTitle -like 'WASEELA*') { Start-Sleep -Seconds 5; return (Get-App) }
  }
  return (Get-App)
}

$p = Get-App
if (-not $p) { $p = Start-App }
if (-not $p) { 'not running'; exit 1 }
$frame = $p.MainWindowHandle
# the frame shows the menu of the active sheet: close every sheet first, so that the main menu is read
for ($round = 0; $round -lt 25; $round++) {
  $a = Clear-Popups $p $frame
  $b = if ($a -eq 0) { Close-Sheets $frame } else { 1 }
  Start-Sleep -Milliseconds 800
  if ($a -eq 0 -and $b -eq 0) { break }
}
$items = New-Object 'System.Collections.Generic.List[string[]]'
[Walk]::Items([Walk]::GetMenu($frame), '', $items)
"menu items: $($items.Count)"
# resume: items already in the result file are not opened again
$done = @{}
if (Test-Path $Out) { Get-Content $Out | Select-Object -Skip 1 | ForEach-Object { $done[($_ -split "`t")[0]] = 1 } }
else { "item`tresult`tseconds`tnew_errors`tdetail" | Set-Content -Path $Out -Encoding utf8 }
foreach ($it in $items) {
  $path, $id, $gray = $it
  if ($done.ContainsKey($path)) { continue }
  if (-not (Get-App)) { $p = Start-App; if (-not $p) { 'cannot restart'; break }; $frame = $p.MainWindowHandle }
  if ($gray) { "$path`tGRAYED`t0`t0`t" | Add-Content -Path $Out -Encoding utf8; continue }
  if ($Skip | Where-Object { $path.StartsWith($_) }) { "$path`tSKIPPED`t0`t0`t" | Add-Content -Path $Out -Encoding utf8; continue }
  $p = Get-App
  $before = Lines; $script:seen = @(); $t0 = Get-Date
  [Walk]::PostMessage($frame, 0x0111, [IntPtr][int]$id, [IntPtr]::Zero) | Out-Null
  Start-Sleep -Seconds $Settle
  if ($Record) {
    # the menu the user sees while the item is open: every item with its path, in order, to compare programs
    New-Item -ItemType Directory -Force $Record | Out-Null
    $cur = New-Object 'System.Collections.Generic.List[string[]]'
    [Walk]::Items([Walk]::GetMenu($frame), '', $cur)
    $name = ($path -replace '[^A-Za-z0-9]+', '_')
    ($cur | ForEach-Object { "$($_[0])`t$($_[2])" }) | Set-Content -Path (Join-Path $Record "$name.txt") -Encoding utf8
  }
  if ($Layout) {
    # the sheets inside the frame and every other window the item opened
    New-Item -ItemType Directory -Force $Layout | Out-Null
    $tree = New-Object 'System.Collections.Generic.List[string]'
    $mdi = [Walk]::Kids($frame) | Where-Object { [Walk]::Class($_) -eq 'MDIClient' } | Select-Object -First 1
    if ($mdi) { foreach ($s in ([Walk]::Kids($mdi) | Where-Object { [Walk]::GetParent($_) -eq $mdi })) { [Walk]::Tree($s, $mdi, 0, $tree) } }
    foreach ($w in [Walk]::Top([uint32]$p.Id)) { if ($w -ne $frame) { [Walk]::Tree($w, [IntPtr]::Zero, 0, $tree) } }
    $name = ($path -replace '[^A-Za-z0-9]+', '_')
    $tree | Set-Content -Path (Join-Path $Layout "$name.txt") -Encoding utf8
  }
  # close what the item opened: popups first (they block), then the sheets, then popups the closing raised
  for ($round = 0; $round -lt 25; $round++) {
    $a = Clear-Popups $p $frame
    if ($a -eq 0) { $b = Close-Sheets $frame } else { $b = 1 }
    Start-Sleep -Milliseconds 800
    if ($a -eq 0 -and $b -eq 0) { break }
    if (-not (Get-App)) { break }
  }
  $state = if (-not (Get-App)) { 'PROGRAM_ENDED' } elseif ((Lines) -gt $before) { 'ERROR' } else { 'OK' }
  $new = if ((Lines) -gt $before) { (Get-Content $log | Select-Object -Skip $before) -join ' || ' } else { '' }
  $detail = (($script:seen | Select-Object -Unique) -join ' | ') + $(if ($new) { ' || ' + $new } else { '' })
  "$path`t$state`t$([int]((Get-Date) - $t0).TotalSeconds)`t$((Lines) - $before)`t$($detail -replace "`t|`r|`n", ' ')" | Add-Content -Path $Out -Encoding utf8
}
'done'
