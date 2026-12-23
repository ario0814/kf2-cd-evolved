<#
.SYNOPSIS
  Runs every automatic check of CD Evolved in one go (ROADMAP #24).

.DESCRIPTION
  1. Builds the packages (tools/Build-CD.ps1 -Full), unless -NoBuild.
  2. Checks the translation files (tools/Check-Localization.ps1).
  3. Runs the web tests: the cycle parser (page/test.js), the tier list
     scoring (page/tierlist/test.js), the cycle editor (page/editor/test.js), the
     stats pages (page/stats/test.js) and the command list and guide
     (page/commands/test.js), and the fleet page's (tools/fleet/test.js).
  4. With -Scores, compares the in-game cycle scores with the web tier list
     (tools/Check-CycleScores.ps1; starts the game once).
  5. With -Log, counts the warnings from CD Evolved's own classes in the last
     game log (tools/Analyze-Log.ps1 -OursOnly).

  Stops at the first failing step and exits with 1.

.EXAMPLE
  pwsh tools/Run-Checks.ps1
  pwsh tools/Run-Checks.ps1 -NoBuild -Log
#>
param(
  [switch]$NoBuild,
  [switch]$Scores,
  [switch]$Log
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$results = @()

function Invoke-Step([string]$Name, [scriptblock]$Body) {
  Write-Host "== $Name" -ForegroundColor Cyan
  $sw = [Diagnostics.Stopwatch]::StartNew()
  try {
    & $Body
    if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { throw "exit code $LASTEXITCODE" }
    $script:results += [pscustomobject]@{ Step = $Name; Result = 'OK'; Seconds = [Math]::Round($sw.Elapsed.TotalSeconds, 1) }
  }
  catch {
    $script:results += [pscustomobject]@{ Step = $Name; Result = "FAILED: $_"; Seconds = [Math]::Round($sw.Elapsed.TotalSeconds, 1) }
    $script:results | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
    exit 1
  }
}

if (-not $NoBuild) {
  Invoke-Step 'Build' { & pwsh -NoProfile -File (Join-Path $root 'tools/Build-CD.ps1') -Full }
}
Invoke-Step 'Localization' {
  $out = & pwsh -NoProfile -File (Join-Path $root 'tools/Check-Localization.ps1') 2>&1
  $line = $out | Where-Object { $_ -match 'Errors:\s*(\d+)' } | Select-Object -Last 1
  Write-Host $line
  if ($line -notmatch 'Errors:\s*0\b') { throw 'translation errors' }
}
Invoke-Step 'Web: cycle parser' { & node (Join-Path $root 'page/test.js') }
Invoke-Step 'Web: tier list' { & node (Join-Path $root 'page/tierlist/test.js') }
Invoke-Step 'Cycle collection' { & node (Join-Path $root 'tools/cycles-collection.js') check }
Invoke-Step 'Web: cycle editor' { & node (Join-Path $root 'page/editor/test.js') }
Invoke-Step 'Web: stats pages' { & node (Join-Path $root 'page/stats/test.js') }
Invoke-Step 'Web: page frame' { & node (Join-Path $root 'page/shell/test.js') }
Invoke-Step 'Web: commands and guide' { & node (Join-Path $root 'page/commands/test.js') }
Invoke-Step 'Web: translation review' { & node (Join-Path $root 'page/l10n/test.js') }
Invoke-Step 'Fleet page' { & node (Join-Path $root 'tools/fleet/test.js') }
if ($Scores) {
  Invoke-Step 'Cycle scores (game vs web)' { & pwsh -NoProfile -File (Join-Path $root 'tools/Check-CycleScores.ps1') }
}
if ($Log) {
  Invoke-Step 'Warnings from CD Evolved in the last log' { & pwsh -NoProfile -File (Join-Path $root 'tools/Analyze-Log.ps1') -OursOnly }
}

$results | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
Write-Host 'All checks passed.' -ForegroundColor Green
