# Types into the edit box that is currently shown inside the main window of the program started from -Folder
# (a DataWindow's floating edit), by window messages.  -Text: characters; -Keys: Enter, Tab, Down, Up, Esc, F2 ...
# (comma list, sent after the text).  Never touches another process.
param(
  [string]$Folder = 'C:\Projects\Abuzar\pbrun',
  [string]$Text = '',
  [string]$Keys = '',
  [int]$DelayMs = 60,
  [string]$Window = '',         # a dialog of the program, by title, instead of the main window
  [string]$At = ''              # 'x,y' in the picture of that window: the edit box under this point
)
Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class TypeIn {
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static List<IntPtr> Kids(IntPtr parent) {
    var res = new List<IntPtr>();
    EnumChildWindows(parent, (h, l) => { res.Add(h); return true; }, IntPtr.Zero);
    return res;
  }
  public static string Class(IntPtr h) { var s = new StringBuilder(100); GetClassName(h, s, 100); return s.ToString(); }
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder s, int n);
  public static List<IntPtr> Top(uint pid) {
    var res = new List<IntPtr>();
    EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) res.Add(h); return true; }, IntPtr.Zero);
    return res;
  }
  public static string Text(IntPtr h) { var s = new StringBuilder(300); GetWindowText(h, s, 300); return s.ToString(); }
}
"@
$full = (Resolve-Path $Folder).Path.TrimEnd('\')
$p = Get-Process abuzar -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($full, [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1
if (-not $p) { 'not running'; exit 1 }
$edit = $null
$top = if ($Window) { [TypeIn]::Top([uint32]$p.Id) | Where-Object { [TypeIn]::Text($_) -eq $Window } | Select-Object -First 1 } else { $p.MainWindowHandle }
if (-not $top) { "no window '$Window'"; exit 1 }
foreach ($k in [TypeIn]::Kids($top)) {
  if ([TypeIn]::Class($k) -match '^(Edit|PBEDIT\d*)$' -and [TypeIn]::IsWindowVisible($k)) {      # PBEDIT: number and date columns
    $r = New-Object TypeIn+RECT; [TypeIn]::GetWindowRect($k, [ref]$r) | Out-Null
    if ($At) {
      $o = New-Object TypeIn+RECT; [TypeIn]::GetWindowRect($top, [ref]$o) | Out-Null
      $x, $y = $At -split ',' | ForEach-Object { [int]$_ }
      if ($o.Left + $x -lt $r.Left -or $o.Left + $x -gt $r.Right -or $o.Top + $y -lt $r.Top -or $o.Top + $y -gt $r.Bottom) { continue }
    }
    if ($r.Right - $r.Left -gt 1) { $edit = $k; break }
  }
}
if (-not $edit) { 'no visible edit box'; exit 1 }
$vk = @{ Enter = 13; Tab = 9; Down = 40; Up = 38; Esc = 27; F2 = 113; Home = 36; End = 35; Delete = 46 }
foreach ($ch in $Text.ToCharArray()) { [TypeIn]::PostMessage($edit, 0x0102, [IntPtr][int]$ch, [IntPtr]1) | Out-Null; Start-Sleep -Milliseconds $DelayMs }
foreach ($key in ($Keys -split ',' | Where-Object { $_ })) {
  $code = $vk[$key.Trim()]
  if (-not $code) { "unknown key $key"; continue }
  [TypeIn]::PostMessage($edit, 0x0100, [IntPtr]$code, [IntPtr]1) | Out-Null
  if ($code -eq 13 -or $code -eq 9) { [TypeIn]::PostMessage($edit, 0x0102, [IntPtr]$code, [IntPtr]1) | Out-Null }
  [TypeIn]::PostMessage($edit, 0x0101, [IntPtr]$code, [IntPtr]0xC0000001) | Out-Null
  Start-Sleep -Milliseconds 400
}
"typed into edit $edit"
