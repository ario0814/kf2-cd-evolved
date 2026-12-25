<#
.SYNOPSIS
  Sets up a Killing Floor 2 dedicated server to run CD Evolved, and writes a start script.

.DESCRIPTION
  For a KF2 dedicated server folder (the one with Binaries\Win64\KFServer.exe, installed
  with SteamCMD: app 232130), this script:
    1. Makes the server's config files if the server was never started (starts it once in the
       background, waits for the files, stops it).
    2. Gets CD Evolved onto the server:
         -WorkshopId <id>      the Workshop item (CD Evolved is 3862165189): sets it in
                               PCServer-KFEngine.ini (SteamWorkshopDownload and
                               ServerSubscribedWorkshopItems), and writes CDEvolved-<n>-update.cmd,
                               which fetches or updates it with SteamCMD before each start.
                               Players get it from the Workshop when they join.
         -LocalPackage <dir>   copies a package folder (dist\package from Make-Dist.ps1) into
                               KFGame\BrewedPC\CDEvolved and KFGame\Localization, for testing
                               before the Workshop upload. Players then need the files too.
       Either way it copies the welcome screen pictures (config\web\images\cdevolved\welcome-1.png
       to welcome-3.png) into KFGame\Web\images\cdevolved, where the server's web server serves
       them (Workshop items carry no web files). Other files there are left alone.
    3. Turns on the WebAdmin (KFWeb.ini), sets the server name, and an admin password: a new
       random one written to <ServerDir>\CDEvolved-<n>-admin.txt unless -AdminPasswordFile
       names a file that holds one (the password never goes on the command line).
    4. Writes <ServerDir>\Start-CDEvolved-<n>.cmd that starts the server with CD Evolved, and
       <ServerDir>\Watch-CDEvolved-<n>.cmd that starts it under the watchdog (#50): restarted when
       it crashes or hangs, with a crash report and an optional Discord notice. The watchdog
       (Watch-CDServer.ps1) and Collect-CrashReport.ps1 are copied to <ServerDir>\CDEvolved-tools.

  More than one server on the same machine: run it again with -Instance 2, 3, ... Each
  instance gets its own config folder (KFGame\Config\CDEvolved-<n>, -ConfigSubDir) and
  its own ports: game 7777+n-1, query 27015+n-1, WebAdmin 8080+n-1. Instance 1 uses the
  normal config folder, so a server set up by hand keeps its settings.

  Each changed file is copied to <file>.bak-<date> first. Nothing is sent anywhere; the
  start script is not run. With -WorkshopId, SteamCMD is downloaded from Valve into
  <ServerDir>\steamcmd when it is not found (-SteamCmd names one that is already there).

.EXAMPLE
  .\tools\New-CDServer.ps1 -ServerDir C:\kf2server -WorkshopId 3862165189 -ServerName 'CD Evolved HoE'

.EXAMPLE
  .\tools\Make-Dist.ps1 -Build
  .\tools\New-CDServer.ps1 -ServerDir C:\kf2server -LocalPackage .\dist\package -Instance 2
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$ServerDir,
    [string]$WorkshopId = '',
    [string]$LocalPackage = '',
    [ValidateRange(1, 20)] [int]$Instance = 1,
    [string]$ServerName = 'CD Evolved',
    [string]$Map = 'KF-BioticsLab',
    [ValidateRange(0, 3)] [int]$Difficulty = 3,
    [ValidateRange(0, 2)] [int]$GameLength = 2,
    [ValidateRange(1, 12)] [int]$MaxPlayers = 6,
    # A file whose first line is the admin password to use (instead of a new random one).
    [string]$AdminPasswordFile = '',
    # steamcmd.exe, for -WorkshopId. Empty: looked for in <ServerDir>\steamcmd, C:\steamcmd and PATH.
    [string]$SteamCmd = '',
    # Seconds to wait for the first start to write the config files.
    [int]$InitTimeout = 180
)

$ErrorActionPreference = 'Stop'
$ServerDir = (Resolve-Path $ServerDir).Path
$exe = Join-Path $ServerDir 'Binaries\Win64\KFServer.exe'
if (-not (Test-Path $exe)) { throw "$exe not found. ServerDir must be the KF2 dedicated server folder (SteamCMD app 232130)." }
if (($WorkshopId -eq '') -eq ($LocalPackage -eq '')) { throw 'Give either -WorkshopId (the Workshop item) or -LocalPackage (a package folder such as dist\package).' }
if ($WorkshopId -ne '' -and $WorkshopId -notmatch '^\d+$') { throw "-WorkshopId must be the item's number (from its Workshop URL)." }

$SubDir = if ($Instance -eq 1) { '' } else { "CDEvolved-$Instance" }
$ConfigDir = Join-Path $ServerDir 'KFGame\Config'
if ($SubDir) { $ConfigDir = Join-Path $ConfigDir $SubDir }
$GamePort = 7777 + $Instance - 1
$QueryPort = 27015 + $Instance - 1
$WebPort = 8080 + $Instance - 1
$SubArg = if ($SubDir) { " -ConfigSubDir=$SubDir" } else { '' }
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

# ---------------------------------------------------------------------------
# ini helpers (the server's ini files are ASCII with CRLF)
# ---------------------------------------------------------------------------
function Read-Ini([string]$Path) {
    [System.Collections.Generic.List[string]]$l = [IO.File]::ReadAllText($Path) -split "`r?`n"
    if ($l.Count -gt 0 -and $l[$l.Count - 1] -eq '') { $l.RemoveAt($l.Count - 1) }
    return , $l
}
function Write-Ini([string]$Path, $Lines) {
    $text = ($Lines -join "`r`n") + "`r`n"
    if ((Test-Path $Path) -and ([IO.File]::ReadAllText($Path) -eq $text)) { return $false }
    if (Test-Path $Path) { Copy-Item $Path "$Path.bak-$Stamp" }
    [IO.File]::WriteAllText($Path, $text, [Text.Encoding]::ASCII)
    return $true
}
# start and end (exclusive) of a section's lines, adding the section at the end if missing
function Find-Section($Lines, [string]$Section) {
    $head = "[$Section]"
    $s = -1
    for ($i = 0; $i -lt $Lines.Count; $i++) { if ($Lines[$i].Trim() -ieq $head) { $s = $i; break } }
    if ($s -lt 0) {
        if ($Lines.Count -gt 0 -and $Lines[$Lines.Count - 1] -ne '') { $Lines.Add('') }
        $Lines.Add($head)
        $s = $Lines.Count - 1
    }
    $e = $s + 1
    while ($e -lt $Lines.Count -and $Lines[$e] -notmatch '^\s*\[') { $e++ }
    # leave the blank lines before the next section outside
    while ($e - 1 -gt $s -and $Lines[$e - 1].Trim() -eq '') { $e-- }
    return @($s, $e)
}
# key=value, replacing every key= line of the section (one value)
function Set-IniValue($Lines, [string]$Section, [string]$Key, [string]$Value) {
    $r = Find-Section $Lines $Section
    $done = $false
    for ($i = $r[1] - 1; $i -gt $r[0]; $i--) {
        if ($Lines[$i] -match "^\s*$([regex]::Escape($Key))\s*=") {
            if (-not $done) { $Lines[$i] = "$Key=$Value"; $done = $true } else { $Lines.RemoveAt($i) }
        }
    }
    if (-not $done) { $Lines.Insert($r[1], "$Key=$Value") }
}
# one more key=value of a list (keys that appear many times), unless it is there already
function Add-IniListValue($Lines, [string]$Section, [string]$Key, [string]$Value, [switch]$First) {
    $r = Find-Section $Lines $Section
    $firstAt = -1
    for ($i = $r[0] + 1; $i -lt $r[1]; $i++) {
        if ($Lines[$i] -match "^\s*$([regex]::Escape($Key))\s*=\s*(.*)$") {
            if ($Matches[1].Trim() -ieq $Value) { return }
            if ($firstAt -lt 0) { $firstAt = $i }
        }
    }
    $at = if ($First -and $firstAt -ge 0) { $firstAt } else { $r[1] }
    $Lines.Insert($at, "$Key=$Value")
}

# ---------------------------------------------------------------------------
# 1. config files (made by the server's first start)
# ---------------------------------------------------------------------------
$need = 'PCServer-KFGame.ini', 'PCServer-KFEngine.ini', 'KFWeb.ini'
$missing = $need | Where-Object { -not (Test-Path (Join-Path $ConfigDir $_)) }
if ($missing) {
    Write-Host "The config files are not there yet ($($missing -join ', ')): starting the server once to make them..."
    $p = Start-Process $exe -ArgumentList "$Map -Port=$GamePort -QueryPort=$QueryPort -WebAdminPort=$WebPort$SubArg" -WorkingDirectory $ServerDir -WindowStyle Minimized -PassThru
    $deadline = (Get-Date).AddSeconds($InitTimeout)
    try {
        while ((Get-Date) -lt $deadline) {
            Start-Sleep 3
            if (-not ($need | Where-Object { -not (Test-Path (Join-Path $ConfigDir $_)) })) { Start-Sleep 5; break }
            if ($p.HasExited) { throw "The server stopped during its first start (exit code $($p.ExitCode)). See KFGame\Logs\Launch.log." }
        }
    } finally {
        if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force; $p.WaitForExit(10000) | Out-Null }
    }
    $missing = $need | Where-Object { -not (Test-Path (Join-Path $ConfigDir $_)) }
    if ($missing) { throw "The server did not write $($missing -join ', ') in $InitTimeout seconds." }
}

# ---------------------------------------------------------------------------
# 2. CD Evolved itself
# ---------------------------------------------------------------------------
$changed = @()
$engPath = Join-Path $ConfigDir 'PCServer-KFEngine.ini'
$eng = Read-Ini $engPath
if ($WorkshopId) {
    Add-IniListValue $eng 'IpDrv.TcpNetDriver' 'DownloadManagers' 'OnlineSubsystemSteamworks.SteamWorkshopDownload' -First
    Add-IniListValue $eng 'OnlineSubsystemSteamworks.KFWorkshopSteamworks' 'ServerSubscribedWorkshopItems' $WorkshopId
    if (-not $SteamCmd) {
        $own = Join-Path $ServerDir 'steamcmd\steamcmd.exe'
        $SteamCmd = @($own, 'C:\steamcmd\steamcmd.exe') | Where-Object { Test-Path $_ } | Select-Object -First 1
        if (-not $SteamCmd) { $SteamCmd = (Get-Command steamcmd.exe -ErrorAction SilentlyContinue).Source }
        if (-not $SteamCmd) {
            Write-Host "Downloading SteamCMD (Valve) to $(Split-Path $own) ..."
            New-Item -ItemType Directory -Force (Split-Path $own) | Out-Null
            $zip = Join-Path (Split-Path $own) 'steamcmd.zip'
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -UseBasicParsing 'https://steamcdn-a.akamaihd.net/client/installer/steamcmd.zip' -OutFile $zip
            Expand-Archive -LiteralPath $zip -DestinationPath (Split-Path $own) -Force
            Remove-Item -LiteralPath $zip
            $SteamCmd = $own
        }
    }
    $SteamCmd = (Resolve-Path $SteamCmd).Path
} else {
    $pkg = (Resolve-Path $LocalPackage).Path
    $brewed = Join-Path $pkg 'BrewedPC'
    if (-not (Test-Path (Join-Path $brewed 'CDEvolved.u'))) { throw "$brewed\CDEvolved.u not found. Make the package with tools\Make-Dist.ps1 first." }
    $dest = Join-Path $ServerDir 'KFGame\BrewedPC\CDEvolved'
    New-Item -ItemType Directory -Force $dest | Out-Null
    Copy-Item (Join-Path $brewed '*') $dest -Recurse -Force
    $loc = Join-Path $pkg 'Localization'
    if (Test-Path $loc) {
        Get-ChildItem $loc -Directory | ForEach-Object {
            $to = Join-Path $ServerDir "KFGame\Localization\$($_.Name)"
            New-Item -ItemType Directory -Force $to | Out-Null
            Copy-Item (Join-Path $_.FullName '*') $to -Force
        }
    }
    $changed += "KFGame\BrewedPC\CDEvolved (copied from $pkg)"
}
if (Write-Ini $engPath $eng) { $changed += $engPath }

# welcome screen pictures (CD_Welcome): served from KFGame\Web by the server's web server
$webSrc = Join-Path $PSScriptRoot '..\config\web'
if (Test-Path $webSrc) {
    $webSrc = (Resolve-Path $webSrc).Path
    Get-ChildItem $webSrc -Recurse -File | ForEach-Object {
        $to = Join-Path $ServerDir ('KFGame\Web' + $_.FullName.Substring($webSrc.Length))
        if (-not (Test-Path $to) -or (Get-FileHash $to).Hash -ne (Get-FileHash $_.FullName).Hash) {
            New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
            Copy-Item $_.FullName $to -Force
            $changed += $to
        }
    }
}

# ---------------------------------------------------------------------------
# 3. WebAdmin, server name, admin password
# ---------------------------------------------------------------------------
$webPath = Join-Path $ConfigDir 'KFWeb.ini'
$web = Read-Ini $webPath
Set-IniValue $web 'IpDrv.WebServer' 'bEnabled' 'true'
Set-IniValue $web 'IpDrv.WebServer' 'ListenPort' "$WebPort"
if (Write-Ini $webPath $web) { $changed += $webPath }

$pwFile = Join-Path $ServerDir "CDEvolved-$Instance-admin.txt"
if ($AdminPasswordFile) {
    $pw = (Get-Content -LiteralPath $AdminPasswordFile -TotalCount 1).Trim()
    if ($pw -eq '') { throw "$AdminPasswordFile has no password on its first line." }
    $pwNote = "the password in $AdminPasswordFile"
} elseif (Test-Path $pwFile) {
    $pw = (Get-Content -LiteralPath $pwFile -TotalCount 1).Trim()
    $pwNote = "the password in $pwFile (kept from the last run)"
} else {
    $chars = 'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789'.ToCharArray()
    $bytes = New-Object byte[] 16
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    $pw = -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
    Set-Content -LiteralPath $pwFile -Value $pw -Encoding ASCII
    $pwNote = "a new password, saved in $pwFile"
}
if ($pw -match '[\s"]') { throw 'The admin password must not contain spaces or double quotes.' }

$gamePath = Join-Path $ConfigDir 'PCServer-KFGame.ini'
$game = Read-Ini $gamePath
Set-IniValue $game 'Engine.GameReplicationInfo' 'ServerName' $ServerName
Set-IniValue $game 'Engine.AccessControl' 'AdminPassword' $pw
if (Write-Ini $gamePath $game) { $changed += $gamePath }
$pw = $null

# ---------------------------------------------------------------------------
# 4. start script
# ---------------------------------------------------------------------------
$url = "${Map}?Game=CDEvolved.CD_Survival?Difficulty=${Difficulty}?GameLength=${GameLength}?MaxPlayers=${MaxPlayers}"
$cmdPath = Join-Path $ServerDir "Start-CDEvolved-$Instance.cmd"
$updateName = "CDEvolved-$Instance-update.cmd"
$cmd = @(
    '@echo off',
    "rem CD Evolved server $Instance (written by New-CDServer.ps1). Ports: game $GamePort, query $QueryPort, WebAdmin $WebPort.",
    'cd /d "%~dp0"',
    "if exist `"%~dp0$updateName`" call `"%~dp0$updateName`"",
    "start `"CD Evolved $Instance`" Binaries\Win64\KFServer.exe `"$url`" -Port=$GamePort -QueryPort=$QueryPort -WebAdminPort=$WebPort$SubArg"
) -join "`r`n"
if (-not (Test-Path $cmdPath) -or ([IO.File]::ReadAllText($cmdPath) -ne "$cmd`r`n")) {
    [IO.File]::WriteAllText($cmdPath, "$cmd`r`n", [Text.Encoding]::ASCII)
    $changed += $cmdPath
}

# the watchdog (#50): the same server, restarted when it crashes or hangs
$toolDir = Join-Path $ServerDir 'CDEvolved-tools'
New-Item -ItemType Directory -Force -Path $toolDir | Out-Null
foreach ($tool in 'Watch-CDServer.ps1', 'Collect-CrashReport.ps1', 'Update-CDWorkshop.ps1') {
    $src = Join-Path $PSScriptRoot $tool
    $dst = Join-Path $toolDir $tool
    if (-not (Test-Path $dst) -or (Get-FileHash $src).Hash -ne (Get-FileHash $dst).Hash) {
        Copy-Item -LiteralPath $src -Destination $dst -Force
        $changed += $dst
    }
}
# the Workshop item, fetched or updated before each start (not for a local package)
$updatePath = Join-Path $ServerDir $updateName
if ($WorkshopId) {
    $update = @(
        '@echo off',
        "rem Fetches or updates CD Evolved from the Workshop (written by New-CDServer.ps1). Run by the start script and the watchdog.",
        "powershell -NoProfile -ExecutionPolicy Bypass -File `"%~dp0CDEvolved-tools\Update-CDWorkshop.ps1`" -ServerDir `"%~dp0.`" -WorkshopId $WorkshopId -SteamCmd `"$SteamCmd`""
    ) -join "`r`n"
    if (-not (Test-Path $updatePath) -or ([IO.File]::ReadAllText($updatePath) -ne "$update`r`n")) {
        [IO.File]::WriteAllText($updatePath, "$update`r`n", [Text.Encoding]::Default)
        $changed += $updatePath
    }
} elseif (Test-Path $updatePath) {
    Remove-Item -LiteralPath $updatePath
    $changed += "$updatePath (removed)"
}
$serverArgs = "`"$url`" -Port=$GamePort -QueryPort=$QueryPort -WebAdminPort=$WebPort$SubArg"
$watchPath = Join-Path $ServerDir "Watch-CDEvolved-$Instance.cmd"
$watch = @(
    '@echo off',
    "rem CD Evolved server $Instance under the watchdog (written by New-CDServer.ps1): restarted when it crashes or hangs.",
    "rem Stop it for good: create CDEvolved-$Instance.stop in this folder. Discord notices: put a webhook URL in CDEvolved-$Instance-webhook.txt.",
    'cd /d "%~dp0"',
    "powershell -NoProfile -ExecutionPolicy Bypass -File `"%~dp0CDEvolved-tools\Watch-CDServer.ps1`" -ServerDir `"%~dp0.`" -Instance $Instance -WebPort $WebPort$(if ($SubDir) { " -ConfigSubDir $SubDir" }) -Arguments `"$($serverArgs -replace '"', '\"')`""
) -join "`r`n"
if (-not (Test-Path $watchPath) -or ([IO.File]::ReadAllText($watchPath) -ne "$watch`r`n")) {
    [IO.File]::WriteAllText($watchPath, "$watch`r`n", [Text.Encoding]::ASCII)
    $changed += $watchPath
}

# ---------------------------------------------------------------------------
Write-Host ''
Write-Host "CD Evolved server $Instance is set up in $ServerDir"
Write-Host "  CD Evolved:   $(if ($WorkshopId) { "Workshop item $WorkshopId (fetched with SteamCMD before each start)" } else { 'local copy (players need the same files)' })"
Write-Host "  Config:       $ConfigDir"
Write-Host "  Ports:        game $GamePort (UDP), query $QueryPort (UDP), WebAdmin $WebPort (TCP)"
Write-Host "  WebAdmin:     http://localhost:$WebPort/ServerAdmin/  user Admin, $pwNote"
Write-Host "  Start:        $cmdPath"
Write-Host "  Watchdog:     $watchPath (restarts it after a crash or a hang)"
Write-Host "  Changed:      $(if ($changed) { $changed -join "`n                " } else { 'nothing (already set up)' })"
