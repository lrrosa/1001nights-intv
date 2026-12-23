# Save a PNG of XRoar's window (the real artifact colours).
#   pwsh coco/tools/winshot.ps1 OUT.png
# Uses PrintWindow, so only XRoar's own window is captured, even when other
# windows cover it.  Fails (and saves nothing) if the copy comes out blank.
param([string]$Out = "xroar.png")
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class W32 {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
"@
[W32]::SetProcessDPIAware() | Out-Null
$p = Get-Process xroar -ErrorAction Stop | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
if (-not $p) { throw "no XRoar window" }
$r = New-Object W32+RECT
[W32]::GetWindowRect($p.MainWindowHandle, [ref]$r) | Out-Null
$w = $r.R - $r.L; $h = $r.B - $r.T
$bmp = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($bmp)
$hdc = $g.GetHdc()
$ok = [W32]::PrintWindow($p.MainWindowHandle, $hdc, 2)   # PW_RENDERFULLCONTENT
$g.ReleaseHdc($hdc)
if (-not $ok) { throw "PrintWindow failed" }
# blank (all one colour) means the window could not be read
$c0 = $bmp.GetPixel([int]($w / 2), [int]($h / 2)); $same = $true
foreach ($y in 60, [int]($h / 3), [int]($h * 2 / 3)) {
    foreach ($x in 80, [int]($w / 3), [int]($w * 2 / 3)) {
        if ($bmp.GetPixel($x, $y) -ne $c0) { $same = $false }
    }
}
if ($same) { throw "the window copy is blank" }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
"saved $Out ($w x $h)"
