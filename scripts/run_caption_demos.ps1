param(
    [string]$Repo = '',
    [string]$LabRoot = '',
    [string]$HostPython = '',
    [string]$Only = '',
    [int]$TimeoutSec = 600,
    [int]$Retries = 1,
    [switch]$SkipCli,
    [switch]$KeepService
)
# ---------------------------------------------------------------------------
# run_caption_demos.ps1 - run the whole Pascal demo suite of this zCaption
# repository in --auto mode against a locally started service, then summarise.
#
#   .\scripts\run_caption_demos.ps1 -LabRoot <prepared data root>
#
# Environment:
#   CAPTION_LAB_ROOT  data root with models\, envs\ (and repos\OFA for zCaption-OFA)
#   CAPTION_LF_PYTHON host Python (3.10+, standard library + vendor\lingofuse) - optional
# Every GUI demo gets a hard timeout and one retry: a demo that hangs is
# killed, restarted once, and reported as failed if it hangs again.
# Screenshots -> demos\screenshots, *_result.json next to the exe,
# summary -> logs\demo_suite_summary.json
# ---------------------------------------------------------------------------
$ErrorActionPreference = 'Stop'
if (-not $Repo) { $Repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path }
if (-not (Test-Path -LiteralPath $Repo)) { throw "repo not found: $Repo" }
if (-not $LabRoot) { $LabRoot = $env:CAPTION_LAB_ROOT }
if (-not $LabRoot) { throw 'Pass -LabRoot <data root> or set CAPTION_LAB_ROOT (see docs\BUILD_AND_RUN.md)' }
if (-not (Test-Path -LiteralPath $LabRoot)) { throw "data root not found: $LabRoot" }
if (-not $HostPython) {
    if ($env:CAPTION_LF_PYTHON) { $HostPython = $env:CAPTION_LF_PYTHON }
    else {
        foreach ($c in @((Join-Path $env:SystemDrive 'Python314\python.exe'), (Join-Path $env:SystemDrive 'Python313\python.exe'), (Join-Path $env:SystemDrive 'Python312\python.exe'), (Join-Path $env:SystemDrive 'Python311\python.exe'))) {
            if (Test-Path -LiteralPath $c) { $HostPython = $c; break }
        }
        if (-not $HostPython) { $HostPython = 'python' }
    }
}
$env:CAPTION_LAB_ROOT = $LabRoot
$env:HF_HUB_OFFLINE = '1'
$env:TRANSFORMERS_OFFLINE = '1'
$env:PYTHONIOENCODING = 'utf-8'

$root = (Resolve-Path -LiteralPath $Repo).Path
$name = Split-Path -Leaf $root
$pascal = Join-Path $root 'demos\pascal'
$bin = Join-Path $pascal 'Binary'
$shots = Join-Path $root 'demos\screenshots'
$logDir = Join-Path $root 'logs'
New-Item -ItemType Directory -Force -Path $shots, $logDir | Out-Null
$img = Join-Path $root 'demos\assets\park_dog.jpg'

function Say([string]$m) { Write-Output ("[{0:HH:mm:ss}] {1}" -f (Get-Date), $m) }

function Stop-CaptionPython {
    Get-CimInstance Win32_Process -Filter "Name='python.exe'" |
        Where-Object { $_.CommandLine -and ($_.CommandLine -match 'caption_lf_service\.py' -or $_.CommandLine -match 'captionlf\.workers\.worker_main') } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

function Start-CaptionService {
    $svcLog = Join-Path $logDir 'caption_service_stdout.log'
    $svcErr = Join-Path $logDir 'caption_service_stderr.log'
    if (Test-Path $svcLog) { Remove-Item -LiteralPath $svcLog -Force -ErrorAction SilentlyContinue }
    $p = Start-Process -FilePath $HostPython -ArgumentList '-X', 'utf8', (Join-Path $root 'caption_lf_service.py') -WorkingDirectory $root -RedirectStandardOutput $svcLog -RedirectStandardError $svcErr -WindowStyle Hidden -PassThru
    for ($i = 0; $i -lt 180; $i++) {
        Start-Sleep -Milliseconds 500
        if ((Test-Path $svcLog) -and (Select-String -Path $svcLog -Pattern 'listening on' -Quiet)) { return $p }
        if ($p.HasExited) { break }
    }
    throw "service did not start; see $svcLog / $svcErr"
}

# 1. clear stale services so only this repo answers ipc:caption
Stop-CaptionPython
Start-Sleep -Seconds 2

# 2. start this repo's service (the host python spawns the 3.11 worker itself)
$svc = Start-CaptionService
Say ("service started pid={0} log={1}" -f $svc.Id, (Join-Path $logDir 'caption_service_stdout.log'))

$results = @()

# 3. CLI demo (console, synchronous)
$cli = Get-ChildItem -LiteralPath $bin -Filter '_*_CLI.exe' | Select-Object -First 1
if ($cli -and (-not $Only -or $cli.BaseName -like "*$Only*") -and (-not $SkipCli)) {
    $cliLog = Join-Path $logDir 'cli_auto.log'
    $t0 = Get-Date
    $out = & $cli.FullName "--image=$img" 2>&1
    $code = $LASTEXITCODE
    $out | Out-File -FilePath $cliLog -Encoding UTF8
    $sec = [int]((Get-Date) - $t0).TotalSeconds
    $results += [pscustomobject]@{ demo = $cli.BaseName; kind = 'cli'; exit = $code; pass = ($code -eq 0); detail = ''; sec = $sec }
    Say ("CLI {0} exit={1} ({2}s)" -f $cli.BaseName, $code, $sec)
}

# 4. GUI demos
$guis = Get-ChildItem -LiteralPath $bin -Filter '_*.exe' | Where-Object { $_.Name -notlike '*_CLI.exe' } | Sort-Object Name
foreach ($exe in $guis) {
    if ($Only -and ($exe.BaseName -notlike "*$Only*")) { continue }
    $stem = $exe.BaseName.TrimStart('_').ToLower()
    $shot = Join-Path $shots ($stem + '.png')
    $glog = Join-Path $logDir ($stem + '_gui.log')
    $gerr = Join-Path $logDir ($stem + '_gui.err.log')
    $resPath = Join-Path $bin ($exe.BaseName + '_result.json')

    $pass = $false; $detail = 'no result json'; $exit = -1; $sec = 0
    for ($attempt = 1; $attempt -le ($Retries + 1); $attempt++) {
        if (Test-Path $resPath) { Remove-Item -LiteralPath $resPath -Force -ErrorAction SilentlyContinue }
        if (Test-Path $shot) { Remove-Item -LiteralPath $shot -Force -ErrorAction SilentlyContinue }
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $p = Start-Process -FilePath $exe.FullName -ArgumentList '--auto', "--image=$img", "--shot=$shot" -WorkingDirectory $bin -RedirectStandardOutput $glog -RedirectStandardError $gerr -PassThru
        $timedOut = $false
        while (-not $p.HasExited) {
            if ($sw.Elapsed.TotalSeconds -ge $TimeoutSec) { $timedOut = $true; break }
            Start-Sleep -Milliseconds 300
        }
        if ($timedOut) {
            try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }
            Stop-CaptionPython
            Start-Sleep -Seconds 2
            $svc = Start-CaptionService
            $detail = "timeout after $TimeoutSec s (attempt $attempt)"
            $sec += [int]$sw.Elapsed.TotalSeconds
            Say ("GUI {0} TIMEOUT attempt {1} after {2}s" -f $exe.BaseName, $attempt, $TimeoutSec)
            continue
        }
        $sw.Stop()
        try { $p.WaitForExit(5000) | Out-Null } catch { }
        $exit = $p.ExitCode
        $sec = [int]$sw.Elapsed.TotalSeconds
        $pass = $false; $detail = 'no result json'
        if (Test-Path $resPath) {
            try {
                $j = Get-Content $resPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $pass = [bool]$j.all_pass
                $detail = "passed=$($j.passed)/$($j.total)"
            } catch { $detail = 'bad result json' }
        }
        if ($null -eq $exit) { if ($pass) { $exit = 0 } else { $exit = 1 } }
        break
    }
    $good = ($pass -and ($exit -eq 0))
    $results += [pscustomobject]@{ demo = $exe.BaseName; kind = 'gui'; exit = $exit; pass = $good; detail = $detail; sec = $sec }
    Say ("GUI {0} exit={1} pass={2} {3} ({4}s)" -f $exe.BaseName, $exit, $pass, $detail, $sec)
}

# 5. stop service and workers
if (-not $KeepService) {
    if (-not $svc.HasExited) { Stop-Process -Id $svc.Id -Force -ErrorAction SilentlyContinue }
    Stop-CaptionPython
}

# 6. summary
$sum = [pscustomobject]@{ repo = $name; generated_at = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'); demos = $results }
$sum | ConvertTo-Json -Depth 6 | Out-File -FilePath (Join-Path $logDir 'demo_suite_summary.json') -Encoding UTF8
$fails = @($results | Where-Object { -not $_.pass }).Count
Say ("SUMMARY {0}: total={1} failed={2}" -f $name, $results.Count, $fails)
