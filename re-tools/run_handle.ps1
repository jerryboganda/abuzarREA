# Prints the window handle of the -Index-th visible control (top to bottom) of a class in a window of the program
# started from -Folder, so a caller can post a message to it.  Never touches another process.
param(
  [string]$Folder = 'C:\Projects\Abuzar\pbrun',
  [Parameter(Mandatory)][string]$Window,
  [Parameter(Mandatory)][string]$Class,
  [int]$Index = 1
)
Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class Handle {
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
  public struct RECT { public int Left, Top, Right, Bottom; }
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
  public static string Text(IntPtr h) { var s = new StringBuilder(300); GetWindowText(h, s, 300); return s.ToString(); }
  public static string Class(IntPtr h) { var s = new StringBuilder(100); GetClassName(h, s, 100); return s.ToString(); }
}
"@
$full = (Resolve-Path $Folder).Path.TrimEnd('\')
$p = Get-Process abuzar -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith("$full\", [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1
if (-not $p) { 'not running'; exit 1 }
$top = [Handle]::Top([uint32]$p.Id) | Where-Object { [Handle]::Text($_) -eq $Window } | Select-Object -First 1
if (-not $top) { "no window '$Window'"; exit 1 }
$found = foreach ($k in [Handle]::Kids($top)) {
  if ([Handle]::Class($k) -match $Class -and [Handle]::IsWindowVisible($k)) {
    $r = New-Object Handle+RECT; [Handle]::GetWindowRect($k, [ref]$r) | Out-Null
    [pscustomobject]@{ h = $k; y = $r.Top; x = $r.Left }
  }
}
$one = @($found | Sort-Object y, x)[$Index - 1]
if (-not $one) { 'no such control'; exit 1 }
$one.h.ToInt64()
