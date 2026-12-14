<#
.SYNOPSIS
  Build (and optionally launch) the CD packages with the KF2 SDK.

.DESCRIPTION
  1. Links each package folder of this repo into KFGame\Src with a junction,
     so edits in the repo are compiled directly.
  2. Makes sure KFEditor.ini lists the packages under [ModPackages] in dependency order.
  3. Copies CombinedSound.upk and the localization files into Unpublished\BrewedPC.
  4. Runs "KFEditor.exe make" and prints the errors and warnings from Launch.log.
  5. With -Launch, starts the game on the unpublished build.

  Run KFEditor.exe once by hand before the first build, so that KFEditor.ini exists.

.EXAMPLE
  .\tools\Build-CD.ps1
.EXAMPLE
  .\tools\Build-CD.ps1 -Full -Launch -Map KF-Nuked
#>
[CmdletBinding()]
param(
    [string]$KF2Root = 'D:\SteamLibrary\steamapps\common\killingfloor2',
    [string]$UserGameDir = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame'),
    # Dependency order matters: CombinedCD2 needs SpawnCycle and CustomHUD, CombinedCDContent needs CombinedCD2.
    [string[]]$Packages = @('CustomHUD', 'SpawnCycle', 'CombinedCD2', 'CombinedCDContent'),
    [switch]$Full,
    [switch]$Launch,
    [string]$Map = 'KF-Nuked',
    [string]$GameMode = 'CombinedCD2.CD_Survival'
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path $PSScriptRoot -Parent
$Editor = Join-Path $KF2Root 'Binaries\Win64\KFEditor.exe'
$Game = Join-Path $KF2Root 'Binaries\Win64\KFGame.exe'
$EditorIni = Join-Path $UserGameDir 'Config\KFEditor.ini'
$SrcDir = Join-Path $UserGameDir 'Src'
$Brewed = Join-Path $UserGameDir 'Unpublished\BrewedPC'
$LogFile = Join-Path $UserGameDir 'Logs\Launch.log'

# --- Preconditions -----------------------------------------------------------
if (-not (Test-Path $Editor)) {
    throw "KFEditor.exe not found: $Editor`nInstall 'Killing Floor 2' and 'Killing Floor 2 - SDK' from Steam, or pass -KF2Root."
}
if (-not (Test-Path $EditorIni)) {
    throw "KFEditor.ini not found: $EditorIni`nStart KFEditor.exe once by hand so the config is generated, then retry."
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
# Drop existing entries for our packages, then re-add them in order right after the header.
$end = $lines.FindIndex($header + 1, [Predicate[string]] { param($l) $l.Trim().StartsWith('[') })
if ($end -lt 0) { $end = $lines.Count }
for ($i = $end - 1; $i -gt $header; $i--) {
    if ($lines[$i] -match '^\s*ModPackages\s*=\s*(\S+)\s*$' -and $Packages -contains $Matches[1]) { $lines.RemoveAt($i) }
}
$insert = $header + 1
foreach ($pkg in $Packages) { $lines.Insert($insert, "ModPackages=$pkg"); $insert++ }
Set-Content -Path $EditorIni -Value $lines -Encoding ASCII

# --- 3. Content and localization ---------------------------------------------
New-Item -ItemType Directory -Force $Brewed | Out-Null
Get-ChildItem $RepoRoot -Recurse -Filter *.upk -File |
    Where-Object { $_.FullName -notmatch '\\\.git\\' } |
    ForEach-Object { Copy-Item $_.FullName -Destination $Brewed -Force }
Get-ChildItem (Join-Path $RepoRoot 'Localization') -Directory | ForEach-Object {
    $dest = Join-Path $Brewed "Localization\$($_.Name)"
    New-Item -ItemType Directory -Force $dest | Out-Null
    Copy-Item (Join-Path $_.FullName '*') -Destination $dest -Force
}

# --- 4. Compile --------------------------------------------------------------
$makeArgs = @('make', '-useunpublished')
if ($Full) { $makeArgs += '-full' }
Write-Host "Running: $Editor $($makeArgs -join ' ')"
$proc = Start-Process -FilePath $Editor -ArgumentList $makeArgs -Wait -PassThru -NoNewWindow

if (Test-Path $LogFile) {
    $issues = Select-String -Path $LogFile -Pattern '(Error|Warning|Critical)[,:]' | ForEach-Object { $_.Line }
    if ($issues) { $issues | ForEach-Object { Write-Host $_ } }
    $errors = @($issues | Where-Object { $_ -match 'Error[,:]|Critical' })
    Write-Host ("Errors: {0}  Warnings: {1}" -f $errors.Count, (@($issues).Count - $errors.Count))
}
if ($proc.ExitCode -ne 0) { throw "KFEditor make failed (exit code $($proc.ExitCode)). See $LogFile" }
Write-Host "Build succeeded. Output: $(Join-Path $Brewed 'Script')"

# --- 5. Launch ---------------------------------------------------------------
if ($Launch) {
    Start-Process -FilePath $Game -ArgumentList @("$Map?Game=$GameMode", '-useunpublished', '-log')
}
