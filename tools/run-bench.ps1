param(
    [string]$Map = "gm_flatgrass",
    [switch]$Smoke,
    [switch]$SecondInstance,
    [switch]$Windowed,
    [switch]$ForceForeground,
    [switch]$ForceCloseIdle,
    [int]$TimeoutSec = 900,
    [int]$IdleThresholdSec = 120
)
$ErrorActionPreference = "Stop"

$Repo = Split-Path -Parent $PSScriptRoot
$Gmod = "E:\Steam\steamapps\common\GarrysMod"
$GmDir = Join-Path $Gmod "garrysmod"
$DataDir = Join-Path $GmDir "data\zz_ui_bench"
$HtmlDir = Join-Path $GmDir "html\zz_bench"
$AddonDir = Join-Path $GmDir "addons\zz_ui_bench"
$ResultsDir = Join-Path $Repo "bench\results"
$CaptureScript = Join-Path $PSScriptRoot "capture-window.ps1"
$CfgPath = Join-Path $GmDir "cfg\config.cfg"
$ExpectedW = 2560
$ExpectedH = 1600
if ($Windowed) { $ExpectedW = 1280; $ExpectedH = 720 }
$Stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$RunDir = Join-Path $ResultsDir ("run_" + $Stamp)

function Log([string]$msg) {
    $line = "[" + (Get-Date -Format "HH:mm:ss") + "] " + $msg
    Write-Host $line
    Add-Content -Path (Join-Path $ResultsDir "runner.log") -Value $line -Encoding utf8
}

New-Item -ItemType Directory -Force -Path $ResultsDir | Out-Null
New-Item -ItemType Directory -Force -Path $RunDir | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $RunDir "shots") | Out-Null

if (-not (Test-Path $Gmod)) { throw "Garrys Mod not found at $Gmod" }
if (-not (Test-Path (Join-Path $Gmod "gmod.exe"))) { throw "gmod.exe not found" }

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace ZzWin {
    public struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }
    public static class Native {
        [DllImport("user32.dll")] public static extern bool GetLastInputInfo(ref LASTINPUTINFO plii);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hwnd);
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int cmd);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int cx, int cy, uint flags);
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out RECT r);
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    }
}
"@

[ZzWin.Native]::SetProcessDPIAware() | Out-Null

$existing = Get-Process -Name gmod -ErrorAction SilentlyContinue
$windowProcs = $existing | Where-Object { $_.MainWindowHandle -ne 0 }
if ($windowProcs) {
    $lii = New-Object ZzWin.LASTINPUTINFO
    $lii.cbSize = [System.Runtime.InteropServices.Marshal]::SizeOf($lii)
    [ZzWin.Native]::GetLastInputInfo([ref]$lii) | Out-Null
    $idleMs = [Environment]::TickCount - [int64]$lii.dwTime
    if ($idleMs -lt 0) { $idleMs = $idleMs + 4294967296 }
    $idleSec = [Math]::Round($idleMs / 1000.0)
    $fg = [ZzWin.Native]::GetForegroundWindow()
    $fgPid = 0
    [ZzWin.Native]::GetWindowThreadProcessId($fg, [ref]$fgPid) | Out-Null
    $gmodPids = ($windowProcs | ForEach-Object { $_.Id }) -join ","
    Log ("existing gmod window pid=" + $gmodPids + " foreground_pid=" + $fgPid + " idle=" + $idleSec + "s")
    if ($SecondInstance) {
        Log "second-instance mode: keeping the existing session untouched"
    } elseif (-not $ForceCloseIdle -and ($idleSec -lt $IdleThresholdSec -or $windowProcs.Id -contains $fgPid)) {
        $reason = "active gmod session detected (idle=" + $idleSec + "s, foreground_pid=" + $fgPid + "); refusing to close it"
        Log $reason
        Set-Content -Path (Join-Path $ResultsDir "abort_reason.txt") -Value $reason
        exit 2
    } else {
        Log ("closing existing gmod session (force=" + $ForceCloseIdle + ", idle=" + $idleSec + "s)")
        Stop-Process -Name gmod -Force
        Start-Sleep -Seconds 4
    }
}

if (-not (Get-Process -Name steam -ErrorAction SilentlyContinue)) { throw "Steam is not running" }

if (Test-Path $CfgPath) {
    Copy-Item $CfgPath (Join-Path $RunDir "config.before.cfg") -Force
    Log "backed up config.cfg"
}

Log "deploy addon -> $AddonDir"
robocopy (Join-Path $Repo "bench\addon") $AddonDir /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy addon failed: $LASTEXITCODE" }
New-Item -ItemType Directory -Force -Path $HtmlDir | Out-Null
Copy-Item (Join-Path $Repo "bench\pages\index.html") (Join-Path $HtmlDir "index.html") -Force
$DemoSrc = Join-Path $Repo "demo\ui"
if (Test-Path (Join-Path $DemoSrc "index.html")) {
    Log "deploy demo -> $HtmlDir\demo"
    robocopy $DemoSrc (Join-Path $HtmlDir "demo") /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy demo failed: $LASTEXITCODE" }
} else {
    Log "demo/ui not present yet; showcase will fall back to the test page"
}

if (Test-Path $DataDir) {
    $resolved = (Resolve-Path $DataDir).Path
    if (-not $resolved.StartsWith($GmDir)) { throw "refusing to delete unexpected path $resolved" }
    Remove-Item -Recurse -Force $DataDir
}
New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
if ($Smoke) { Set-Content -Path (Join-Path $DataDir "mode.txt") -Value "smoke" -NoNewline }

$consoleLogPath = Join-Path $GmDir "console.log"
$chromiumLogPath = Join-Path $Gmod "chromium.log"
foreach ($logPath in @($consoleLogPath, $chromiumLogPath)) {
    if (Test-Path $logPath) { Remove-Item $logPath -Force -ErrorAction SilentlyContinue }
}
try {
    $cpuName = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
    $gpu = Get-CimInstance Win32_VideoController | Select-Object -First 1
    $os = Get-CimInstance Win32_OperatingSystem
    $cs = Get-CimInstance Win32_ComputerSystem
    $machine = [ordered]@{
        cpu = $cpuName
        gpu = $gpu.Name
        gpu_driver = $gpu.DriverVersion
        refresh_hz = $gpu.CurrentRefreshRate
        ram_gb = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
        os = $os.Caption
        os_version = $os.Version
        expected_resolution = ($ExpectedW.ToString() + "x" + $ExpectedH)
        launch_mode = $(if ($Windowed) { "windowed 1280x720 (diagnostic)" } else { "borderless 2560x1600" })
    }
    [IO.File]::WriteAllText((Join-Path $RunDir "machine.json"), ($machine | ConvertTo-Json), (New-Object System.Text.UTF8Encoding($false)))
} catch { Log ("machine info failed: " + $_.Exception.Message) }

Log "cleared console.log and chromium.log for this run"

$prePids = @(Get-Process -Name gmod -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
Log ("launching GMod map=" + $Map + " smoke=" + $Smoke + " second=" + $SecondInstance + " windowed=" + $Windowed)
$launchArgs = @()
if ($SecondInstance) { $launchArgs += @("-steam", "-condebug", "-novid") }
else { $launchArgs += @("-applaunch", "4000", "-condebug", "-novid") }
if ($Windowed) {
    $launchArgs += @("-windowed", "-w", "1280", "-h", "720")
} else {
    $launchArgs += @("-windowed", "-noborder", "-w", "2560", "-h", "1600")
}
$launchArgs += @("+map", $Map, "+fps_max", "0")
if ($SecondInstance) {
    Start-Process -FilePath (Join-Path $Gmod "gmod.exe") -ArgumentList $launchArgs -WorkingDirectory $Gmod
} else {
    Start-Process -FilePath "E:\Steam\steam.exe" -ArgumentList $launchArgs
}

$statusPath = Join-Path $DataDir "status.json"
$launchAt = Get-Date
$deadline = $launchAt.AddSeconds($TimeoutSec)
$gmodWindow = $null
$lastPhase = ""
$sawMine = $false
$showcaseCaptured = $false
$envChecked = $false
$envBad = $false
$engineW = 0
$engineH = 0
$ulxLoaded = $false
$shotBad = $false
$csvPath = Join-Path $RunDir "process_samples.csv"
"timestamp,phase,gmod_proc_count,working_set_mb,private_mb,cpu_seconds,main_ws_mb,renderer_ws_mb,utility_ws_mb" | Set-Content -Path $csvPath -Encoding utf8

while ((Get-Date) -lt $deadline) {
    $all = Get-Process -Name gmod -ErrorAction SilentlyContinue
    $mine = @($all | Where-Object { $prePids -notcontains $_.Id })
    if ($mine.Count -eq 0) {
        if ($sawMine) { Log "gmod exited"; break }
        if (((Get-Date) - $launchAt).TotalSeconds -gt 150) { Log "gmod did not start within 150s"; break }
        Start-Sleep -Seconds 2
        continue
    }
    $sawMine = $true
    if (-not $gmodWindow) {
        $gmodWindow = $mine | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
        if ($gmodWindow) {
            try {
                $r = New-Object ZzWin+RECT
                [ZzWin.Native]::GetWindowRect($gmodWindow.MainWindowHandle, [ref]$r) | Out-Null
                Log ("game window rect: " + ($r.Right - $r.Left) + "x" + ($r.Bottom - $r.Top) + " at " + $r.Left + "," + $r.Top)
            } catch {}
        }
    }
    if ($gmodWindow -and $gmodWindow.MainWindowHandle -ne 0 -and ($SecondInstance -eq $false -or $ForceForeground)) {
        try {
            [ZzWin.Native]::ShowWindow($gmodWindow.MainWindowHandle, 9) | Out-Null
            [ZzWin.Native]::SetForegroundWindow($gmodWindow.MainWindowHandle) | Out-Null
        } catch {}
    }

    $phase = ""
    if (Test-Path $statusPath) {
        try {
            $st = Get-Content $statusPath -Raw | ConvertFrom-Json
            $phase = [string]$st.phase
            if ($phase -ne $lastPhase) {
                Log ("phase=" + $phase + " case=" + [string]$st.case)
                $lastPhase = $phase
            }
        } catch { }
    }

    if (-not $envChecked) {
        $resPath = Join-Path $DataDir "results.json"
        if (Test-Path $resPath) {
            $res = $null
            try { $res = Get-Content $resPath -Raw | ConvertFrom-Json } catch { $res = $null }
            if ($res -and $res.env -and $res.env.scrw -and $res.env.scrh) {
                $scrw = [int]$res.env.scrw
                $scrh = [int]$res.env.scrh
                Log ("engine resolution: " + $scrw + "x" + $scrh + " (expected " + $ExpectedW + "x" + $ExpectedH + ")")
                if ($scrw -ne $ExpectedW -or $scrh -ne $ExpectedH) {
                    $envBad = $true
                    Log "ERROR: engine resolution is wrong; aborting this run to avoid collecting stretched frames"
                    Get-Process -Name gmod -ErrorAction SilentlyContinue | Where-Object { $prePids -notcontains $_.Id } | Stop-Process -Force -ErrorAction SilentlyContinue
                    break
                }
                $engineW = $scrw
                $engineH = $scrh
                $ulxLoaded = [bool]$res.env.ulx_loaded
                $envChecked = $true
            }
        }
    }

    if ($phase -eq "showcase" -and -not $showcaseCaptured) {
        Start-Sleep -Seconds 3
        $shotPath = Join-Path $RunDir "shots\ingame-showcase.png"
        $shotBad = $true
        try {
            $cap = & powershell -NoProfile -ExecutionPolicy Bypass -File $CaptureScript -OutputPath $shotPath -ExpectedWidth $ExpectedW -ExpectedHeight $ExpectedH
            Log ("capture " + $cap)
            $capJson = $cap | ConvertFrom-Json
            if ($capJson.size_matches_screen -and -not $capJson.blank) {
                $shotBad = $false
            } else {
                Log ("ERROR: screenshot gate failed (size_matches_screen=" + $capJson.size_matches_screen + ", blank=" + $capJson.blank + ")")
            }
        } catch {
            Log ("capture failed: " + $_.Exception.Message)
        }
        if ($shotBad) {
            Set-Content -Path (Join-Path $DataDir "continue.flag") -Value "1" -NoNewline
            Log "aborting run because the screenshot is not valid"
            Get-Process -Name gmod -ErrorAction SilentlyContinue | Where-Object { $prePids -notcontains $_.Id } | Stop-Process -Force -ErrorAction SilentlyContinue
            break
        }
        $showcaseCaptured = $true
        Set-Content -Path (Join-Path $DataDir "continue.flag") -Value "1" -NoNewline
        Log "wrote continue.flag"
        $flagAt = Get-Date
        while (((Get-Date) - $flagAt).TotalSeconds -lt 8) {
            if (-not (Get-Process -Name gmod -ErrorAction SilentlyContinue)) { break }
            Start-Sleep -Seconds 2
        }
        $stillUp = @(Get-Process -Name gmod -ErrorAction SilentlyContinue | Where-Object { $prePids -notcontains $_.Id })
        if ($stillUp.Count -gt 0) {
            Log "game did not quit after continue.flag; stopping it"
            $stillUp | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 4
        }
        $left = @(Get-Process -Name gmod -ErrorAction SilentlyContinue | Where-Object { $prePids -notcontains $_.Id })
        if ($left.Count -gt 0) {
            Log "stopping lingering gmod child processes"
            $left | Stop-Process -Force -ErrorAction SilentlyContinue
        }
        break
    }

    if ($phase -eq "aborted") { Log "benchmark aborted by addon"; break }

    $ws = [math]::Round((($mine | Measure-Object WorkingSet64 -Sum).Sum) / 1MB, 1)
    $priv = [math]::Round((($mine | Measure-Object PrivateMemorySize64 -Sum).Sum) / 1MB, 1)
    $cpuSec = ($mine | ForEach-Object { $_.TotalProcessorTime.TotalSeconds } | Measure-Object -Sum).Sum
    $cpu = [math]::Round($cpuSec, 1)
    $mainWs = 0.0; $rendererWs = 0.0; $utilityWs = 0.0
    try {
        $cim = Get-CimInstance Win32_Process -Filter "Name='gmod.exe'" -ErrorAction SilentlyContinue
        foreach ($pr in $mine) {
            $row = $cim | Where-Object { $_.ProcessId -eq $pr.Id }
            $mb = $pr.WorkingSet64 / 1MB
            if ($row -and $row.CommandLine -match '--type=renderer') { $rendererWs += $mb }
            elseif ($row -and $row.CommandLine -match '--type=utility') { $utilityWs += $mb }
            else { $mainWs += $mb }
        }
    } catch {}
    $mainWs = [math]::Round($mainWs, 1); $rendererWs = [math]::Round($rendererWs, 1); $utilityWs = [math]::Round($utilityWs, 1)
    Add-Content -Path $csvPath -Value ((Get-Date -Format "HH:mm:ss") + "," + $phase + "," + $mine.Count + "," + $ws + "," + $priv + "," + $cpu + "," + $mainWs + "," + $rendererWs + "," + $utilityWs) -Encoding utf8
    Start-Sleep -Seconds 2
}

if (Test-Path $statusPath) { Copy-Item $statusPath (Join-Path $RunDir "status.json") -Force }
$resultsPath = Join-Path $DataDir "results.json"
if (Test-Path $resultsPath) { Copy-Item $resultsPath (Join-Path $RunDir "results.json") -Force }
$consoleLog = Join-Path $GmDir "console.log"
if (Test-Path $consoleLog) { Copy-Item $consoleLog (Join-Path $RunDir "console.log") -Force }
$chromiumLog = Join-Path $Gmod "chromium.log"
if (Test-Path $chromiumLog) { Copy-Item $chromiumLog (Join-Path $RunDir "chromium.log") -Force }

Start-Sleep -Seconds 2
$left = @(Get-Process -Name gmod -ErrorAction SilentlyContinue | Where-Object { $prePids -notcontains $_.Id })
if ($left.Count -gt 0) {
    Log "benchmark gmod still running after collection; stopping it"
    $left | Stop-Process -Force -ErrorAction SilentlyContinue
}

if ((Test-Path $CfgPath) -and (Test-Path (Join-Path $RunDir "config.before.cfg"))) {
    $before = Get-FileHash (Join-Path $RunDir "config.before.cfg") -Algorithm SHA256
    $after = Get-FileHash $CfgPath -Algorithm SHA256
    if ($before.Hash -ne $after.Hash) {
        Copy-Item (Join-Path $RunDir "config.before.cfg") $CfgPath -Force
        Log "config.cfg changed during run; restored the backup"
    } else {
        Log "config.cfg unchanged"
    }
}

$summary = [ordered]@{
    run_dir = $RunDir
    finished = (Get-Date -Format "yyyy-MM-dd_HH:mm:ss")
    second_instance = [bool]$SecondInstance
    expected_resolution = ($ExpectedW.ToString() + "x" + $ExpectedH)
    engine_resolution = (($engineW.ToString()) + "x" + ($engineH.ToString()))
    engine_resolution_ok = ($envChecked -and -not $envBad)
    ulx_loaded = $ulxLoaded
    screenshot_ok = (-not $shotBad)
    results_present = (Test-Path (Join-Path $RunDir "results.json"))
    console_present = (Test-Path (Join-Path $RunDir "console.log"))
    showcase_shot = (Test-Path (Join-Path $RunDir "shots\ingame-showcase.png"))
}
if (Test-Path (Join-Path $RunDir "results.json")) {
    try {
        $res = Get-Content (Join-Path $RunDir "results.json") -Raw | ConvertFrom-Json
        $summary.cases_total = @($res.cases).Count
        $summary.cases_ok = @($res.cases | Where-Object { $_.ok }).Count
    } catch { }
}
[IO.File]::WriteAllText((Join-Path $RunDir "summary.json"), ($summary | ConvertTo-Json -Compress), (New-Object System.Text.UTF8Encoding($false)))
Write-Host ($summary | ConvertTo-Json)
Log "done"