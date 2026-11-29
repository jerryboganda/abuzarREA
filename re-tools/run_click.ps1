# Clicks in the program started from -Folder by window messages (no mouse movement, no focus change).  -X / -Y are
# pixels of the picture run_shot.ps1 saves of the target window: the main window, or the one titled -Window.
# -Double clicks twice.  Never touches another process.
param(
  [string]$Folder = 'C:\Projects\Abuzar\pbrun',
  [Parameter(Mandatory)][int]$X,
  [Parameter(Mandatory)][int]$Y,
  [string]$Window = '',
  [string]$Class = '',          # a top-level window without a title (a drop-down list) by its class, e.g. '^pbdw'
  [switch]$Double
)
Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class Click {
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool IsWindowEnabled(IntPtr hWnd);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr hWnd, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hWnd, uint msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
  [DllImport("user32.dll")] public static extern IntPtr ChildWindowFromPointEx(IntPtr parent, POINT p, uint flags);
  [DllImport("user32.dll")] public static extern bool ScreenToClient(IntPtr hWnd, ref POINT p);
  public struct RECT { public int Left, Top, Right, Bottom; }
  public struct POINT { public int X, Y; }
  public static List<IntPtr> Top(uint pid) {
    var res = new List<IntPtr>();
    EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) res.Add(h); return true; }, IntPtr.Zero);
    return res;
  }
  public static string Text(IntPtr h) { var s = new StringBuilder(300); GetWindowText(h, s, 300); return s.ToString(); }
  public static string Class(IntPtr h) { var s = new StringBuilder(100); GetClassName(h, s, 100); return s.ToString(); }
  // the deepest visible child under a screen point
  public static IntPtr At(IntPtr h, int sx, int sy) {
    while (true) {
      var p = new POINT(); p.X = sx; p.Y = sy; ScreenToClient(h, ref p);
      IntPtr c = ChildWindowFromPointEx(h, p, 0x0001 | 0x0002);   // skip invisible and disabled
      if (c == IntPtr.Zero || c == h) return h;
      h = c;
    }
  }
}
"@
$full = (Resolve-Path $Folder).Path.TrimEnd('\')
$p = Get-Process abuzar -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith("$full\", [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1
if (-not $p) { 'not running'; exit 1 }
$top = if ($Window) { [Click]::Top([uint32]$p.Id) | Where-Object { [Click]::Text($_) -eq $Window } | Select-Object -First 1 }
  elseif ($Class) { [Click]::Top([uint32]$p.Id) | Where-Object { [Click]::Class($_) -match $Class } | Select-Object -First 1 }
  else { $p.MainWindowHandle }
if (-not $top) { "no window '$Window'"; exit 1 }
$r = New-Object Click+RECT; [Click]::GetWindowRect($top, [ref]$r) | Out-Null
$sx = $r.Left + $X; $sy = $r.Top + $Y
$h = [Click]::At($top, $sx, $sy)
$pt = New-Object Click+POINT; $pt.X = $sx; $pt.Y = $sy; [Click]::ScreenToClient($h, [ref]$pt) | Out-Null
$l = [IntPtr](($pt.Y -shl 16) -bor ($pt.X -band 0xFFFF))
$msgs = @(@(0x0201, 1), @(0x0202, 0))
if ($Double) { $msgs += @(@(0x0203, 1), @(0x0202, 0)) }
foreach ($m in $msgs) { [Click]::PostMessage($h, $m[0], [IntPtr]$m[1], $l) | Out-Null; Start-Sleep -Milliseconds 80 }
"clicked $([Click]::Class($h)) at $($pt.X),$($pt.Y)"
