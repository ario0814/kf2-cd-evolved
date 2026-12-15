<#
.SYNOPSIS
  Checks that the in-game cycle scores (CD_CycleScorer) match the web tier list (scoring.js).

.DESCRIPTION
  Starts KF2 with the built (unpublished) CD Evolved on KF-Nuked with ?CDScoreDump=1,
  waits until the game has written every preset's score to the log and quit (it closes the
  game itself after the timeout), and compares the log with page/tierlist/scoring.js (node page/tierlist/compare-game.js).
  Build first with tools/Build-CD.ps1. Needs Node.js and Steam running.

.EXAMPLE
  & tools\Check-CycleScores.ps1
#>
[CmdletBinding()]
param(
    [string]$KF2Path = 'D:\SteamLibrary\steamapps\common\killingfloor2',
    [int]$TimeoutSeconds = 180
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$exe = Join-Path $KF2Path 'Binaries\Win64\KFGame.exe'
$log = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame\Logs\Launch.log'
if (-not (Test-Path $exe)) { throw "KFGame.exe not found: $exe" }
if (Get-Process KFGame -ErrorAction SilentlyContinue) { throw 'KF2 is already running. Close it first.' }

$started = Get-Date
$game = Start-Process -FilePath $exe -PassThru -ArgumentList @(
    'KF-Nuked?Game=CDEvolved.CD_Survival?CDScoreDump=1', '-useunpublished', '-log',
    '-windowed', '-resx=640', '-resy=360', '-nostartupmovies')
Write-Host "Started KF2 (pid $($game.Id)); waiting for the score dump..."

# The game writes the scores and quits by itself (its log is buffered until then).
$null = $game.WaitForExit($TimeoutSeconds * 1000)
if (-not $game.HasExited) {
    $null = $game.CloseMainWindow()
    if (-not $game.WaitForExit(30000)) { Stop-Process -Id $game.Id -Force }
}
Start-Sleep -Seconds 1

# Copy the log (the next start overwrites it).
$copy = Join-Path $env:TEMP 'cdevolved-scoredump.log'
if (Test-Path $log) { Copy-Item $log $copy -Force }
if (-not (Select-String -Path $copy -Pattern 'CDSCORE_DONE' -Quiet)) { throw "No complete score dump within $TimeoutSeconds s. Log: $copy" }

& node (Join-Path $repo 'page\tierlist\compare-game.js') $copy
exit $LASTEXITCODE
