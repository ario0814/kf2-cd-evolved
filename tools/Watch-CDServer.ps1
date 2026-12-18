<#
.SYNOPSIS
  Keeps a CD Evolved server running: restarts it when it stops or hangs (ROADMAP #50).

.DESCRIPTION
  New-CDServer.ps1 copies this script next to the server and writes
  Watch-CDEvolved-<n>.cmd, which runs it. It:
    - starts KFServer.exe with the same arguments as Start-CDEvolved-<n>.cmd and waits;
    - every -CheckEvery seconds asks the server's WebAdmin for a page; when nothing answers
      for -HangAfter seconds (after a -StartGrace for map loading), the server counts as hung
      and is stopped;
    - after a crash or a hang, runs Collect-CrashReport.ps1 (when it is next to this script)
      into <ServerDir>\CDEvolved-crash-reports, and posts a short notice to Discord when
      <ServerDir>\CDEvolved-<n>-webhook.txt holds a webhook URL (the URL is never on the
      command line or in the log);
    - waits before starting again: 15 s, doubled each time the server stops within 5 minutes
      of starting, at most 5 minutes; a server that ran longer starts the count again.
  To stop the server for good, create <ServerDir>\CDEvolved-<n>.stop (or close this window
  and the server's). The file is removed at the next start of the watchdog.

  Every event goes to <ServerDir>\CDEvolved-<n>-watchdog.log.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File Watch-CDServer.ps1 -ServerDir C:\kf2server -Instance 1 -WebPort 8080 -Arguments '"KF-BioticsLab?Game=CDEvolved.CD_Survival" -Port=7777 -QueryPort=27015 -WebAdminPort=8080'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$ServerDir,
    [ValidateRange(1, 20)] [int]$Instance = 1,
    [Parameter(Mandatory)] [int]$WebPort,
    [Parameter(Mandatory)] [string]$Arguments,
    # The server's config folder under KFGame\Config (instances 2 and up), for the crash report.
    [string]$ConfigSubDir = '',
    [int]$CheckEvery = 20,
    [int]$HangAfter = 180,
    [int]$StartGrace = 240,
    # Run once and return after the first stop (for testing).
    [switch]$Once
)

$ErrorActionPreference = 'Stop'
$ServerDir = (Resolve-Path $ServerDir).Path
$exe = Join-Path $ServerDir 'Binaries\Win64\KFServer.exe'
if (-not (Test-Path $exe)) { throw "$exe not found." }
$stopFile = Join-Path $ServerDir "CDEvolved-$Instance.stop"
$logFile = Join-Path $ServerDir "CDEvolved-$Instance-watchdog.log"
$hookFile = Join-Path $ServerDir "CDEvolved-$Instance-webhook.txt"
$reportDir = Join-Path $ServerDir 'CDEvolved-crash-reports'
$collector = Join-Path $PSScriptRoot 'Collect-CrashReport.ps1'

function Write-Event([string]$Text) {
    $line = '{0}  {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Text
    Write-Host $line
    Add-Content -LiteralPath $logFile -Value $line -Encoding UTF8
}

function Test-WebAdmin {
    try {
        $r = Invoke-WebRequest -Uri "http://127.0.0.1:$WebPort/" -UseBasicParsing -TimeoutSec 10 -MaximumRedirection 0 -ErrorAction Stop
        return $true
    } catch {
        # any HTTP answer (a redirect to the login page, 401, 404) means the server's loop runs
        if ($_.Exception.Response) { return $true }
        return $false
    }
}

function Send-Notice([string]$Text) {
    if (-not (Test-Path $hookFile)) { return }
    $url = (Get-Content -LiteralPath $hookFile -TotalCount 1).Trim()
    if ($url -notmatch '^https://(discord\.com|discordapp\.com)/api/webhooks/') {
        Write-Event 'Discord notice skipped: the webhook file does not hold a Discord webhook URL.'
        return
    }
    $body = @{ content = $Text } | ConvertTo-Json -Compress
    try {
        Invoke-RestMethod -Uri $url -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 15 | Out-Null
    } catch {
        Write-Event "Discord notice failed: $($_.Exception.Message -replace 'https://\S+', '<url>')"
    }
}

function Save-CrashReport {
    if (-not (Test-Path $collector)) { return '' }
    try {
        New-Item -ItemType Directory -Force -Path $reportDir | Out-Null
        $out = Join-Path $reportDir ('crash-{0}-{1}.zip' -f $Instance, (Get-Date -Format 'yyyyMMdd-HHmmss'))
        $collectArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $collector, '-ServerDir', $ServerDir, '-OutFile', $out)
        if ($ConfigSubDir) { $collectArgs += @('-ConfigSubDir', $ConfigSubDir) }
        & powershell @collectArgs *> $null
        if (Test-Path $out) { return $out }
    } catch {
        Write-Event "Crash report failed: $($_.Exception.Message)"
    }
    return ''
}

if (Test-Path $stopFile) { Remove-Item -LiteralPath $stopFile -Force }
$delay = 15
Write-Event "Watchdog started for instance $Instance (WebAdmin port $WebPort)."
while ($true) {
    $started = Get-Date
    $proc = Start-Process -FilePath $exe -ArgumentList $Arguments -WorkingDirectory $ServerDir -PassThru
    Write-Event "Server started (process $($proc.Id))."
    $lastAnswer = Get-Date
    $hung = $false
    while (-not $proc.HasExited) {
        Start-Sleep -Seconds $CheckEvery
        if ($proc.HasExited) { break }
        if (((Get-Date) - $started).TotalSeconds -lt $StartGrace) { $lastAnswer = Get-Date; continue }
        if (Test-WebAdmin) {
            $lastAnswer = Get-Date
        } elseif (((Get-Date) - $lastAnswer).TotalSeconds -ge $HangAfter) {
            $hung = $true
            Write-Event "No answer from the WebAdmin for $HangAfter s: stopping the hung server."
            try { Stop-Process -Id $proc.Id -Force } catch { }
            Start-Sleep -Seconds 5
            break
        }
    }
    $code = if ($proc.HasExited) { $proc.ExitCode } else { $null }
    $ran = [int]((Get-Date) - $started).TotalSeconds
    if (Test-Path $stopFile) {
        Write-Event "Server stopped (exit code $code) and $stopFile exists: not restarting."
        break
    }
    $why = if ($hung) { 'hung' } elseif ($code -eq 0) { 'stopped' } else { "crashed (exit code $code)" }
    Write-Event "Server $why after $ran s."
    $report = ''
    if ($hung -or $code -ne 0) { $report = Save-CrashReport }
    if ($report) { Write-Event "Crash report: $report" }
    Send-Notice ("CD Evolved server $Instance $why after $([math]::Round($ran / 60)) min; restarting in $delay s." + $(if ($report) { ' A crash report was saved on the server.' } else { '' }))
    if ($Once) { break }
    Start-Sleep -Seconds $delay
    $delay = if ($ran -lt 300) { [math]::Min($delay * 2, 300) } else { 15 }
}
Write-Event 'Watchdog ended.'
