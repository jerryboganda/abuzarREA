# Compares two PNG screenshots pixel by pixel below a given top margin (the title bar carries a clock).
#   powershell -File png_diff.ps1 -A a.png -B b.png [-Top 60]
# Prints the number of differing pixels, the bounding box of the differences, and the size of each image.
param([string]$A, [string]$B, [int]$Top = 60)
Add-Type -AssemblyName System.Drawing
$imgA = New-Object System.Drawing.Bitmap $A
$imgB = New-Object System.Drawing.Bitmap $B
"sizes: $($imgA.Width)x$($imgA.Height) vs $($imgB.Width)x$($imgB.Height)"
$w = [Math]::Min($imgA.Width, $imgB.Width); $h = [Math]::Min($imgA.Height, $imgB.Height)
$rect = New-Object System.Drawing.Rectangle 0, 0, $w, $h
$da = $imgA.LockBits($rect, 'ReadOnly', 'Format32bppArgb'); $db = $imgB.LockBits($rect, 'ReadOnly', 'Format32bppArgb')
$n = $da.Stride * $h
$ba = [byte[]]::new($n); $bb = [byte[]]::new($n)
[System.Runtime.InteropServices.Marshal]::Copy($da.Scan0, $ba, 0, $n); [System.Runtime.InteropServices.Marshal]::Copy($db.Scan0, $bb, 0, $n)
$imgA.UnlockBits($da); $imgB.UnlockBits($db)
$count = 0; $minx = $w; $miny = $h; $maxx = -1; $maxy = -1
for ($y = $Top; $y -lt $h; $y++) {
  $row = $y * $da.Stride
  for ($x = 0; $x -lt $w; $x++) {
    $i = $row + 4 * $x
    if ($ba[$i] -ne $bb[$i] -or $ba[$i + 1] -ne $bb[$i + 1] -or $ba[$i + 2] -ne $bb[$i + 2]) {
      $count++
      if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }; if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y }
    }
  }
}
if ($count -eq 0) { "identical below y=$Top" } else { "differing pixels: $count, box x $minx..$maxx y $miny..$maxy" }
