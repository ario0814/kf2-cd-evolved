<#
.SYNOPSIS
  Counts the script warnings in a KF2 log and shows the CD health lines (ROADMAP #24).

.DESCRIPTION
  Groups every "ScriptWarning" / "Warning" / "Error" by its message and the
  function that raised it (the indented "Function ..." line under it), so the
  same warning repeated 500 times shows as one row with a count.  Rows from
  CD Evolved's own classes (CD_*, xUI_*, xVote*, KFGUI_*) are marked so the
  goal "zero warnings from our code" can be checked at a glance.

  Also prints the CDHealth lines (health log and event dumps of CD_HealthLog).

.PARAMETER Path
  The log file.  Default: the client's Launch.log.

.PARAMETER Server
  Read the test dedicated server's log (C:\kf2server\KFGame\Logs\Launch.log).

.PARAMETER Top
  Rows to show (default 30).

.PARAMETER OursOnly
  Show only warnings raised in CD Evolved's own classes.

.EXAMPLE
  pwsh tools/Analyze-Log.ps1 -OursOnly
#>
param(
  [string]$Path,
  [switch]$Server,
  [int]$Top = 30,
  [switch]$OursOnly
)

if (-not $Path) {
  if ($Server) { $Path = 'C:\kf2server\KFGame\Logs\Launch.log' }
  else { $Path = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame\Logs\Launch.log' }
}
if (-not (Test-Path $Path)) { throw "Log not found: $Path" }

$lines = Get-Content -LiteralPath $Path
$ours = '(^|[\s.:])(CD_|xUI_|xVote|KFGUI_|CDEvolved)'
$rows = @{}
for ($i = 0; $i -lt $lines.Count; $i++) {
  $l = $lines[$i]
  if ($l -notmatch '^\[[\d.]+\] (ScriptWarning|Warning|Error): (.*)$') { continue }
  $kind = $Matches[1]
  $msg = $Matches[2] -replace "'[^']*_\d+'", "'<obj>'" -replace '\(\d+/\d+\)', '(n/m)'
  $where = ''
  $obj = ''
  for ($j = $i + 1; $j -le [Math]::Min($i + 2, $lines.Count - 1); $j++) {
    if ($lines[$j] -match '^\s+Function (\S+)') { $where = $Matches[1] }
    elseif ($lines[$j] -match '^\s+(\S+) (\S+)') { $obj = $Matches[1] }
  }
  $key = "$kind|$msg|$where"
  if (-not $rows.ContainsKey($key)) {
    $isOurs = ($msg + ' ' + $where + ' ' + $obj) -match $ours
    $rows[$key] = [pscustomobject]@{ Count = 0; Ours = $isOurs; Kind = $kind; Message = $msg; Where = $where; Object = $obj }
  }
  $rows[$key].Count++
}

$list = $rows.Values | Sort-Object Count -Descending
if ($OursOnly) { $list = $list | Where-Object Ours }
$oursTotal = ($rows.Values | Where-Object Ours | Measure-Object Count -Sum).Sum
$allTotal = ($rows.Values | Measure-Object Count -Sum).Sum

Write-Host "Log: $Path"
Write-Host ("Warnings/errors: {0} in {1} kinds; from CD Evolved: {2}" -f [int]$allTotal, $rows.Count, [int]$oursTotal)
$list | Select-Object -First $Top Count, @{n='CD'; e={ if ($_.Ours) { '*' } else { '' } }}, Kind,
  @{n='Message'; e={ $_.Message.Substring(0, [Math]::Min(90, $_.Message.Length)) }}, Where, Object |
  Format-Table -AutoSize | Out-String -Width 260 | Write-Host

$health = $lines | Where-Object { $_ -match '\] CDHealth: ' }
if ($health) {
  Write-Host "CDHealth lines (last 15):"
  $health | Select-Object -Last 15 | ForEach-Object { Write-Host "  $_" }
}
if ($OursOnly -and $oursTotal -gt 0) { exit 1 }
