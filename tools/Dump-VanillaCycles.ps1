<#
.SYNOPSIS
  Samples KF2's own spawning (SpawnCycle=unmodded) in the game and makes the tier list's
  difficulty marks (page/tierlist/data/vanilla.json).

.DESCRIPTION
  KF2 has no fixed cycle of its own: each wave it picks squads at random from its squad lists
  for the length and difficulty. This starts KF2 with the built (unpublished) CD Evolved on
  KF-Nuked with ?CDVanillaDump=<samples>; the game writes that many random Long games per
  difficulty (Normal to Hell on Earth) to the log as CD wave definitions and quits. Then
  node page/tierlist/vanilla.js scores them like any cycle and writes the averages and spreads.
  Build first with tools/Build-CD.ps1, then run node page/tierlist/build.js to put the result
  into the page. Needs Node.js and Steam running. Only needed again when KF2 changes its squads.

.EXAMPLE
  & tools\Dump-VanillaCycles.ps1 -Samples 50
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 100)][int]$Samples = 50,
    [string]$KF2Path = 'D:\SteamLibrary\steamapps\common\killingfloor2',
    [int]$TimeoutSeconds = 240
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$exe = Join-Path $KF2Path 'Binaries\Win64\KFGame.exe'
$log = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame\Logs\Launch.log'
if (-not (Test-Path $exe)) { throw "KFGame.exe not found: $exe" }
if (Get-Process KFGame -ErrorAction SilentlyContinue) { throw 'KF2 is already running. Close it first.' }

$game = Start-Process -FilePath $exe -PassThru -ArgumentList @(
    "KF-Nuked?Game=CDEvolved.CD_Survival?CDVanillaDump=$Samples", '-useunpublished', '-log',
    '-windowed', '-resx=640', '-resy=360', '-nostartupmovies')
Write-Host "Started KF2 (pid $($game.Id)); waiting for $Samples samples per difficulty..."

# The game writes the samples and quits by itself (its log is buffered until then).
$null = $game.WaitForExit($TimeoutSeconds * 1000)
if (-not $game.HasExited) {
    $null = $game.CloseMainWindow()
    if (-not $game.WaitForExit(30000)) { Stop-Process -Id $game.Id -Force }
}
Start-Sleep -Seconds 1

# Copy the log (the next start overwrites it).
$copy = Join-Path $env:TEMP 'cdevolved-vanilladump.log'
if (Test-Path $log) { Copy-Item $log $copy -Force }
if (-not (Select-String -Path $copy -Pattern 'CDVANILLA_DONE' -Quiet)) { throw "No complete dump within $TimeoutSeconds s. Log: $copy" }

& node (Join-Path $repo 'page\tierlist\vanilla.js') $copy
exit $LASTEXITCODE
