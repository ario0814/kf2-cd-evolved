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

  Automatic update (ROADMAP #54): every -UpdateCheckMinutes it asks Steam when the server's
  Workshop items (ServerSubscribedWorkshopItems in PCServer-KFEngine.ini, or -WorkshopIds)
  were last changed. The times seen at the first check are kept in
  <ServerDir>\CDEvolved-<n>-workshop.json; a later time means an update. The server is then
  restarted (CDEvolved-<n>-update.cmd gets the new version first) as soon as nobody is on it, but only
  while the feature autoupdate is on: the admin menu's Features page, !cdfeature autoupdate on,
  or the WebAdmin CD Status page. The watchdog reads that switch and the players from the
  status API (#48), so StatusToken must be set in KFCDEvolved.ini ([CDEvolved.CD_StatsWeb]).
  -UpdateCheckMinutes 0 turns the check off.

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
    # Workshop update check (#54): minutes between checks, 0 = off. Item ids: from the ini when empty.
    [int]$UpdateCheckMinutes = 10,
    [string]$WorkshopIds = '',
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
$workshopState = Join-Path $ServerDir "CDEvolved-$Instance-workshop.json"
$configDir = if ($ConfigSubDir) { Join-Path $ServerDir "KFGame\Config\$ConfigSubDir" } else { Join-Path $ServerDir 'KFGame\Config' }

function Write-Event([string]$Text) {
    $line = '{0}  {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Text
    Write-Host $line
    Add-Content -LiteralPath $logFile -Value $line -Encoding UTF8
}

function Test-WebAdmin {
    # HttpWebRequest, not Invoke-WebRequest: Windows PowerShell 5.1's Invoke-WebRequest throws on the
    # WebAdmin's redirect without giving the answer, which made every check fail there
    try {
        $req = [System.Net.HttpWebRequest]::Create("http://127.0.0.1:$WebPort/")
        $req.AllowAutoRedirect = $false
        $req.Timeout = 10000
        $req.ReadWriteTimeout = 10000
        $req.KeepAlive = $false
        $resp = $req.GetResponse()
        $resp.Close()
        return $true
    } catch {
        # any HTTP answer (a redirect to the login page, 401, 404) means the server's loop runs
        $e = $_.Exception
        while ($e.InnerException -and -not ($e -is [System.Net.WebException])) { $e = $e.InnerException }
        if ($e -is [System.Net.WebException] -and $e.Response) { $e.Response.Close(); return $true }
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

# A value from an ini file (UTF-16 or UTF-8): every Key= line of the section
function Get-IniValues([string]$Path, [string]$Section, [string]$Key) {
    if (-not (Test-Path -LiteralPath $Path)) { return @() }
    $in = $false
    $out = @()
    foreach ($line in Get-Content -LiteralPath $Path) {
        if ($line -match '^\s*\[(.+)\]\s*$') { $in = ($Matches[1] -eq $Section); continue }
        if ($in -and $line -match ('^\s*' + [regex]::Escape($Key) + '\s*=\s*(.*?)\s*$')) { $out += $Matches[1] }
    }
    return $out
}

function Get-WorkshopIdList {
    $ids = if ($WorkshopIds) { $WorkshopIds -split '[,\s]+' } else {
        Get-IniValues (Join-Path $configDir 'PCServer-KFEngine.ini') 'OnlineSubsystemSteamworks.KFWorkshopSteamworks' 'ServerSubscribedWorkshopItems'
    }
    return @($ids | Where-Object { $_ -match '^\d+$' } | Select-Object -Unique)
}

# When Steam says each item was last changed (Unix time), or $null when Steam cannot be asked
function Get-WorkshopTimes([string[]]$Ids) {
    $body = @{ itemcount = $Ids.Count }
    for ($i = 0; $i -lt $Ids.Count; $i++) { $body["publishedfileids[$i]"] = $Ids[$i] }
    try {
        $r = Invoke-RestMethod -Uri 'https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/' -Method Post -Body $body -TimeoutSec 20
    } catch {
        Write-Event "Workshop check failed: $($_.Exception.Message)"
        return $null
    }
    $times = @{}
    foreach ($d in @($r.response.publishedfiledetails)) {
        if ($d.result -eq 1 -and $d.time_updated) { $times[[string]$d.publishedfileid] = [long]$d.time_updated }
    }
    return $times
}

function Read-WorkshopState {
    $state = @{}
    if (Test-Path -LiteralPath $workshopState) {
        try { (Get-Content -LiteralPath $workshopState -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $state[$_.Name] = [long]$_.Value } } catch { }
    }
    return $state
}

function Save-WorkshopState([hashtable]$State) {
    ($State | ConvertTo-Json -Compress) | Set-Content -LiteralPath $workshopState -Encoding UTF8
}

# The items changed since the times kept; an item seen for the first time is only kept
function Find-WorkshopUpdates {
    $ids = Get-WorkshopIdList
    if ($ids.Count -eq 0) { return @() }
    $times = Get-WorkshopTimes $ids
    if ($null -eq $times) { return @() }
    $state = Read-WorkshopState
    $changed = @()
    $save = $false
    foreach ($id in $times.Keys) {
        if (-not $state.ContainsKey($id)) { $state[$id] = $times[$id]; $save = $true }
        elseif ($times[$id] -gt $state[$id]) { $changed += $id }
    }
    if ($save) { Save-WorkshopState $state }
    return $changed
}

# The status API (#48) on the WebAdmin port, or $null. The token is never written to the log.
function Get-ServerStatus {
    $token = @(Get-IniValues (Join-Path $configDir 'KFCDEvolved.ini') 'CDEvolved.CD_StatsWeb' 'StatusToken') | Select-Object -First 1
    if (-not $token) { return $null }
    try {
        return Invoke-RestMethod -Uri ("http://127.0.0.1:$WebPort/cdstats/api/status?token=" + [uri]::EscapeDataString($token)) -TimeoutSec 10 -DisableKeepAlive
    } catch {
        return $null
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
if ($UpdateCheckMinutes -gt 0) {
    $n = (Get-WorkshopIdList).Count
    Write-Event "Workshop update check every $UpdateCheckMinutes min ($n items)."
}
$pending = @()
# the first check runs once the server has loaded: it keeps the times the server started with
$lastUpdateCheck = (Get-Date).AddMinutes(-$UpdateCheckMinutes)
$said = ''
while ($true) {
    # CD Evolved from the Workshop: fetched or updated before each start (New-CDServer.ps1 -WorkshopId)
    $updateCmd = Join-Path $ServerDir "CDEvolved-$Instance-update.cmd"
    if (Test-Path $updateCmd) { & $updateCmd | Out-Host }
    $started = Get-Date
    $proc = Start-Process -FilePath $exe -ArgumentList $Arguments -WorkingDirectory $ServerDir -PassThru
    Write-Event "Server started (process $($proc.Id))."
    $lastAnswer = Get-Date
    $hung = $false
    $updating = $false
    while (-not $proc.HasExited) {
        Start-Sleep -Seconds $CheckEvery
        if ($proc.HasExited) { break }
        if (((Get-Date) - $started).TotalSeconds -lt $StartGrace) { $lastAnswer = Get-Date; continue }
        # Workshop update (#54): ask Steam now and then; once there is one, wait until nobody is on
        if ($UpdateCheckMinutes -gt 0 -and $pending.Count -eq 0 -and ((Get-Date) - $lastUpdateCheck).TotalMinutes -ge $UpdateCheckMinutes) {
            $lastUpdateCheck = Get-Date
            $pending = @(Find-WorkshopUpdates)
            if ($pending.Count -gt 0) { Write-Event "Workshop update found: $($pending -join ', ')." }
        }
        if ($pending.Count -gt 0) {
            $st = Get-ServerStatus
            $note = ''
            if ($null -eq $st) { $note = 'Workshop update waiting: the status API does not answer (set StatusToken in KFCDEvolved.ini).' }
            elseif (-not ($st.features -and $st.features.autoupdate)) { $note = 'Workshop update waiting: the feature autoupdate is off.' }
            elseif (@($st.players).Count -gt 0 -or [int]$st.spectators -gt 0) { $note = 'Workshop update waiting for the players to leave.' }
            else {
                Write-Event 'Nobody is on the server: restarting it for the Workshop update.'
                $updating = $true
                try { Stop-Process -Id $proc.Id -Force } catch { }
                Start-Sleep -Seconds 5
                break
            }
            if ($note -ne $said) { Write-Event $note; $said = $note }
        }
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
    if ($updating) {
        # the times now seen are the ones the server downloads as it starts
        $times = Get-WorkshopTimes (Get-WorkshopIdList)
        if ($times) { $state = Read-WorkshopState; foreach ($id in $times.Keys) { $state[$id] = $times[$id] }; Save-WorkshopState $state }
        Write-Event "Server restarting for the Workshop update ($($pending -join ', '))."
        Send-Notice "CD Evolved server $Instance is restarting for a Workshop update (nobody was on it)."
        $pending = @()
        $said = ''
        $lastUpdateCheck = Get-Date
        $delay = 15
        if ($Once) { break }
        Start-Sleep -Seconds 5
        continue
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
