param(
    [int]$ProcessId = 0,
    [string]$OutputPath = "",
    [string]$WindowTitle = "Garry's Mod",
    [int]$ExpectedWidth = 0,
    [int]$ExpectedHeight = 0
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

if (-not ("ZzCap.Native" -as [type])) {
    Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Runtime.InteropServices;

namespace ZzCap {
    public static class Native {
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr hdc, uint flags);
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out RECT r);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int cmd);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int cx, int cy, uint flags);
        [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    }
}
"@
}

[ZzCap.Native]::SetProcessDPIAware() | Out-Null
if ($ExpectedWidth -le 0 -or $ExpectedHeight -le 0) {
    Add-Type -AssemblyName System.Windows.Forms
    $screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $ExpectedWidth = $screen.Width
    $ExpectedHeight = $screen.Height
}

if ($ProcessId -le 0) {
    $p = Get-Process -Name gmod -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
} else {
    $p = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue
}
if (-not $p) { throw "no gmod process with a window" }
$hwnd = $p.MainWindowHandle
if ($hwnd -eq 0) { throw "process has no main window handle" }

[ZzCap.Native]::ShowWindow($hwnd, 9) | Out-Null
[ZzCap.Native]::SetForegroundWindow($hwnd) | Out-Null
Start-Sleep -Milliseconds 300

$r = New-Object ZzCap.Native+RECT
[ZzCap.Native]::GetWindowRect($hwnd, [ref]$r) | Out-Null
$w = $r.Right - $r.Left
$h = $r.Bottom - $r.Top
if ($w -le 0 -or $h -le 0) { throw "bad window rect: $w x $h" }

$bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$gfx = [System.Drawing.Graphics]::FromImage($bmp)
$hdc = $gfx.GetHdc()
$ok = [ZzCap.Native]::PrintWindow($hwnd, $hdc, 2)
$gfx.ReleaseHdc($hdc)
$gfx.Dispose()

if (-not $OutputPath) { $OutputPath = Join-Path $env:TEMP ("gmodcap-" + [guid]::NewGuid().ToString("N") + ".png") }
$bmp.Save($OutputPath, [System.Drawing.Imaging.ImageFormat]::Png)

$samples = 0; $sum = 0.0; $sumsq = 0.0
for ($y = 0; $y -lt $h; $y += [Math]::Max(1, [int]($h/40))) {
    for ($x = 0; $x -lt $w; $x += [Math]::Max(1, [int]($w/40))) {
        $c = $bmp.GetPixel($x, $y)
        $v = ($c.R + $c.G + $c.B) / 3.0
        $samples++; $sum += $v; $sumsq += $v * $v
    }
}
$mean = $sum / $samples
$variance = ($sumsq / $samples) - ($mean * $mean)
$bmp.Dispose()

$fg = [ZzCap.Native]::GetForegroundWindow()
$fgPid = 0
[ZzCap.Native]::GetWindowThreadProcessId($fg, [ref]$fgPid) | Out-Null

[ordered]@{
    ok = $ok
    path = $OutputPath
    width = $w
    height = $h
    mean = [Math]::Round($mean, 2)
    variance = [Math]::Round($variance, 1)
    blank = ($variance -lt 5)
    foreground_pid = $fgPid
    gmod_pid = $p.Id
    expected_width = $ExpectedWidth
    expected_height = $ExpectedHeight
    size_matches_screen = (($w -eq $ExpectedWidth) -and ($h -eq $ExpectedHeight))
    borderless_fullscreen = (($w -eq $ExpectedWidth) -and ($h -eq $ExpectedHeight) -and $ok)
} | ConvertTo-Json -Compress