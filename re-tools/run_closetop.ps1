# Sends WM_CLOSE (the X button) to the top-level window titled -Window of the program started from -Folder, or lists
# the program's top-level windows when -Window is empty.  -Sheets closes the open sheets of the main window instead.
param([string]$Folder = 'C:\Projects\Abuzar\pbrun', [string]$Window = '', [switch]$Sheets)
Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class CloseTop {
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, string text);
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
if ($Sheets) {
  $mdi = [CloseTop]::FindWindowEx($p.MainWindowHandle, [IntPtr]::Zero, 'MDIClient', $null)
  $sheet = [CloseTop]::FindWindowEx($mdi, [IntPtr]::Zero, $null, $null); $n = 0
  while ($sheet -ne [IntPtr]::Zero) { [CloseTop]::PostMessage($sheet, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null; $n++; $sheet = [CloseTop]::FindWindowEx($mdi, $sheet, $null, $null) }
  "sheets asked to close: $n"; exit 0
}
foreach ($w in [CloseTop]::Top([uint32]$p.Id)) {
  $t = [CloseTop]::Text($w)
  if (-not $Window) { "  '$t'"; continue }
  if ($t -eq $Window) { [CloseTop]::PostMessage($w, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null; "closed '$t'" }
}
