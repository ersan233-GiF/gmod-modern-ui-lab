param(
    [int]$NotForegroundSec = 900,
    [int]$PollSec = 10,
    [int]$MaxHours = 6
)
$ErrorActionPreference = "Stop"
$Repo = Split-Path -Parent $PSScriptRoot
$LogPath = Join-Path $Repo "bench\results\watcher.log"

function WLog([string]$msg) {
    $line = "[" + (Get-Date -Format "HH:mm:ss") + "] " + $msg
    Write-Host $line
    Add-Content -Path $LogPath -Value $line
}

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace ZzWatch {
    public static class Native {
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    }
}
"@

$startedAt = Get-Date
$awaySec = 0
WLog ("waiting: threshold=" + $NotForegroundSec + "s poll=" + $PollSec + "s")
while (((Get-Date) - $startedAt).TotalHours -lt $MaxHours) {
    $procs = @(Get-Process -Name gmod -ErrorAction SilentlyContinue)
    if ($procs.Count -eq 0) {
        WLog "gmod is not running; ready for benchmark"
        exit 0
    }
    $fg = [ZzWatch.Native]::GetForegroundWindow()
    $fgPid = 0
    [ZzWatch.Native]::GetWindowThreadProcessId($fg, [ref]$fgPid) | Out-Null
    $gmodPids = @($procs | ForEach-Object { $_.Id })
    if ($gmodPids -contains $fgPid) {
        if ($awaySec -ne 0) { WLog ("gmod is foreground again; away timer reset from " + $awaySec + "s") }
        $awaySec = 0
    } else {
        $awaySec += $PollSec
        if ($awaySec % 60 -eq 0) { WLog ("gmod in background for " + $awaySec + "s") }
        if ($awaySec -ge $NotForegroundSec) {
            WLog ("gmod has been in background for " + $awaySec + "s; ready for benchmark")
            exit 0
        }
    }
    Start-Sleep -Seconds $PollSec
}
WLog "watcher timed out"
exit 1
