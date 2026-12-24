<#
.SYNOPSIS
  Build (and optionally launch) the CD packages with the KF2 SDK.

.DESCRIPTION
  1. Links each package folder of this repo into KFGame\Src with a junction,
     so edits in the repo are compiled directly.
  2. Makes sure KFEditor.ini lists the packages under [ModPackages] in dependency order.
  3. Copies CombinedSound.upk into Unpublished\BrewedPC and the localization files into KFGame\Localization.
     Runs Make-WebText.ps1, which copies the WebAdmin text of every language into CD_WebText.uc,
     Make-StatsWeb.ps1, which copies the stats pages (page\stats.html) into CD_StatsWebFiles.uc,
     Make-AdminWeb.ps1, which copies the WebAdmin v2 page (page\webadmin) into CD_AdminWebFiles.uc,
     and Make-GuideWeb.ps1, which copies the guide and command list (page\guide.html,
     page\commands.html) into CD_GuideWebFiles.uc.
  4. Runs "KFEditor.exe make" and prints the errors and warnings from Launch.log.
  5. With -Launch, starts the game on the unpublished build.

  If KFEditor.ini does not exist yet, a first "KFEditor make" is run to generate it.

.EXAMPLE
  .\tools\Build-CD.ps1
.EXAMPLE
  .\tools\Build-CD.ps1 -Full -Launch -Map KF-Nuked
#>
[CmdletBinding()]
param(
    [string]$KF2Root = 'D:\SteamLibrary\steamapps\common\killingfloor2',
    [string]$UserGameDir = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame'),
    # Dependency order matters: CDEvolved needs CDEvolvedCycles and CDEvolvedUI, CDEvolvedContent needs CDEvolved.
    [string[]]$Packages = @('CDEvolvedUI', 'CDEvolvedCycles', 'CDEvolved', 'CDEvolvedContent'),
    [switch]$Full,
    [switch]$Launch,
    [string]$Map = 'KF-Nuked',
    [string]$GameMode = 'CDEvolved.CD_Survival'
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path $PSScriptRoot -Parent
$Editor = Join-Path $KF2Root 'Binaries\Win64\KFEditor.exe'
$Game = Join-Path $KF2Root 'Binaries\Win64\KFGame.exe'
$EditorIni = Join-Path $UserGameDir 'Config\KFEditor.ini'
$SrcDir = Join-Path $UserGameDir 'Src'
$Brewed = Join-Path $UserGameDir 'Unpublished\BrewedPC'
$LogDir = Join-Path $UserGameDir 'Logs'

# Runs a KFEditor commandlet and returns the path of the log it wrote.
# KFEditor can stay alive after the commandlet has finished, so completion is detected from the
# "Log file closed" line; a process still running after that is stopped.
function Invoke-KFEditor([string[]]$CmdArgs, [int]$TimeoutSec = 1800) {
    $started = Get-Date
    $proc = Start-Process -FilePath $Editor -ArgumentList ($CmdArgs + @('-unattended', '-nopause')) -PassThru -WindowStyle Hidden
    $log = $null; $closedAt = $null
    while ($true) {
        Start-Sleep -Seconds 2
        if (-not $log) {
            $log = Get-ChildItem $LogDir -Filter 'Launch*.log' -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -ge $started.AddSeconds(-2) -and $_.Name -notmatch 'backup' } |
                Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
        }
        if ($proc.HasExited) { break }
        if ($log -and -not $closedAt -and (Select-String -Path $log -Pattern 'Log file closed' -Quiet)) { $closedAt = Get-Date }
        if ($closedAt -and ((Get-Date) - $closedAt).TotalSeconds -gt 10) {
            Write-Host "KFEditor finished but did not exit; stopping it (pid $($proc.Id))."
            Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
            break
        }
        if (((Get-Date) - $started).TotalSeconds -gt $TimeoutSec) {
            Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
            throw "KFEditor timed out after $TimeoutSec s. Log: $log"
        }
    }
    return $log
}

# --- Preconditions -----------------------------------------------------------
if (-not (Test-Path $Editor)) {
    throw "KFEditor.exe not found: $Editor`nInstall 'Killing Floor 2' and 'Killing Floor 2 - SDK' from Steam, or pass -KF2Root."
}
if (-not (Test-Path $EditorIni)) {
    # KFEditor.ini is generated on the first editor run; a plain "make" with no mod packages creates it.
    Write-Host "KFEditor.ini not found; running KFEditor make once to generate it..."
    Invoke-KFEditor @('make', '-useunpublished') 600 | Out-Null
    if (-not (Test-Path $EditorIni)) { throw "KFEditor.ini was not generated: $EditorIni`nStart KFEditor.exe once by hand, then retry." }
}

# --- 1. Source junctions -----------------------------------------------------
New-Item -ItemType Directory -Force $SrcDir | Out-Null
foreach ($pkg in $Packages) {
    $target = Join-Path $RepoRoot $pkg
    $link = Join-Path $SrcDir $pkg
    if (-not (Test-Path $target)) { throw "Package folder missing in repo: $target" }
    if (Test-Path $link) {
        $item = Get-Item $link -Force
        if ($item.LinkType -eq 'Junction' -and ($item.Target -contains $target)) { continue }
        throw "$link already exists and is not a junction to $target. Move it away, then retry."
    }
    New-Item -ItemType Junction -Path $link -Target $target | Out-Null
    Write-Host "Linked $link -> $target"
}

# --- 2. [ModPackages] in KFEditor.ini ----------------------------------------
$lines = [System.Collections.Generic.List[string]](Get-Content $EditorIni)
$header = $lines.FindIndex([Predicate[string]] { param($l) $l.Trim() -eq '[ModPackages]' })
if ($header -lt 0) {
    $lines.Add('')
    $lines.Add('[ModPackages]')
    $lines.Add('ModPackagesInPath=..\..\KFGame\Src')
    $lines.Add('ModOutputDir=..\..\KFGame\Unpublished\BrewedPC\Script')
    $header = $lines.Count - 3
}
# Drop existing entries for our packages and for packages whose source folder is gone
# (for example after a rename), then re-add ours in order right after the header.
$end = $lines.FindIndex($header + 1, [Predicate[string]] { param($l) $l.Trim().StartsWith('[') })
if ($end -lt 0) { $end = $lines.Count }
for ($i = $end - 1; $i -gt $header; $i--) {
    if ($lines[$i] -match '^\s*ModPackages\s*=\s*(\S+)\s*$') {
        $name = $Matches[1]
        if ($Packages -contains $name) { $lines.RemoveAt($i) }
        elseif (-not (Test-Path (Join-Path $SrcDir $name))) { Write-Host "Removing stale ModPackages entry: $name"; $lines.RemoveAt($i) }
    }
}
$insert = $header + 1
foreach ($pkg in $Packages) { $lines.Insert($insert, "ModPackages=$pkg"); $insert++ }
Set-Content -Path $EditorIni -Value $lines -Encoding ASCII

# --- 3. Content and localization ---------------------------------------------
New-Item -ItemType Directory -Force $Brewed | Out-Null
# Only from the package folders: dist and _local-backup can hold other files with the same name.
$Packages | ForEach-Object { Get-ChildItem (Join-Path $RepoRoot $_) -Recurse -Filter *.upk -File } |
    ForEach-Object { Copy-Item $_.FullName -Destination $Brewed -Force }
# Mod localization is loaded from the user game dir (LocalizationPaths=..\..\KFGame\Localization).
Get-ChildItem (Join-Path $RepoRoot 'Localization') -Directory | ForEach-Object {
    $dest = Join-Path $UserGameDir "Localization\$($_.Name)"
    New-Item -ItemType Directory -Force $dest | Out-Null
    Copy-Item (Join-Path $_.FullName '*') -Destination $dest -Force
}

# The WebAdmin pages carry their text in every language (the dedicated server only reads INT).
& (Join-Path $PSScriptRoot 'Make-WebText.ps1') -RepoRoot $RepoRoot
# The stats pages (page\stats.html) served by the server at /cdstats.
& (Join-Path $PSScriptRoot 'Make-StatsWeb.ps1') -RepoRoot $RepoRoot
& (Join-Path $PSScriptRoot 'Make-AdminWeb.ps1') -RepoRoot $RepoRoot
# The guide and the command list (page\guide.html, page\commands.html) served at /cdguide.
& (Join-Path $PSScriptRoot 'Make-GuideWeb.ps1') -RepoRoot $RepoRoot
# The beginner's guide inside the game (xUI_GuideMenu) from the same text (CD_GuideText.uc).
& node (Join-Path $RepoRoot 'page\guide\build-game.js')
if ($LASTEXITCODE -ne 0) { throw 'page\guide\build-game.js failed' }

# --- 4. Compile --------------------------------------------------------------
$makeArgs = @('make', '-useunpublished')
if ($Full) { $makeArgs += '-full' }
Write-Host "Running: $Editor $($makeArgs -join ' ')"
$log = Invoke-KFEditor $makeArgs
if (-not $log) { throw "No KFEditor log found in $LogDir" }

# Script compiler messages look like "...\Foo.uc(12) : Error, ..." or "... : Warning, ...".
$issues = @(Select-String -Path $log -Pattern '\.uc\(\d+\)|(Error|Warning|Critical)[,:]' | ForEach-Object { $_.Line -replace '^\[\d+\.\d+\]\s*', '' })
$issues | ForEach-Object { Write-Host $_ }
$result = Select-String -Path $log -Pattern '(Success|Failure) - (\d+) error\(s\), (\d+) warning\(s\)' | Select-Object -Last 1
if (-not $result) { throw "Build result line not found. See $log" }
Write-Host $result.Line.Trim()
if ($result.Matches[0].Groups[1].Value -ne 'Success') { throw "KFEditor make failed. See $log" }
Write-Host "Build succeeded. Output: $(Join-Path $Brewed 'Script')"
Write-Host "Log: $log"

# --- 5. Launch ---------------------------------------------------------------
if ($Launch) {
    Start-Process -FilePath $Game -ArgumentList @("$Map?Game=$GameMode", '-useunpublished', '-log')
}
