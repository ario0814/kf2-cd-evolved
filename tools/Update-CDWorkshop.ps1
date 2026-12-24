<#
.SYNOPSIS
  Fetches or updates CD Evolved from the Steam Workshop for a KF2 dedicated server.

.DESCRIPTION
  New-CDServer.ps1 -WorkshopId copies this script to <ServerDir>\CDEvolved-tools and writes
  CDEvolved-<n>-update.cmd, which the start script and the watchdog run before each start.

  The server reads its Workshop settings but does not download the item by itself (Steam answers
  "Access Denied" to its old Steam library), so SteamCMD puts it into the folder the server looks
  in: Binaries\Win64\steamapps\workshop. The server then copies it to KFGame\Cache and keeps using
  that copy, even an outdated one, so the copy is removed when it differs from the item.

  A failure is only a warning: the server starts with the copy from last time.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$ServerDir,
    [Parameter(Mandatory)] [ValidatePattern('^\d+$')] [string]$WorkshopId,
    [Parameter(Mandatory)] [string]$SteamCmd,
    [int]$TimeoutSeconds = 120
)

$ErrorActionPreference = 'Stop'

# .NET rather than Get-FileHash: Windows PowerShell started from PowerShell 7 may not find that one
function Get-Sha([string]$Path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $stream = [IO.File]::OpenRead($Path)
    try { return [BitConverter]::ToString($sha.ComputeHash($stream)) } finally { $stream.Dispose(); $sha.Dispose() }
}

# True when every file under $From is also under $To with the same contents
function Test-SameFiles([string]$From, [string]$To) {
    foreach ($f in Get-ChildItem -LiteralPath $From -Recurse -File) {
        $other = Join-Path $To $f.FullName.Substring($From.Length).TrimStart('\')
        if (-not (Test-Path -LiteralPath $other)) { return $false }
        if ((Get-Sha $f.FullName) -ne (Get-Sha $other)) { return $false }
    }
    return $true
}

$ServerDir = (Resolve-Path $ServerDir).Path.TrimEnd('\')
$bin = Join-Path $ServerDir 'Binaries\Win64'
$item = Join-Path $bin "steamapps\workshop\content\232090\$WorkshopId"
$cache = Join-Path $ServerDir "KFGame\Cache\$WorkshopId"

# one at a time: several servers can share this folder
$lock = New-Object Threading.Mutex($false, "Global\CDEvolvedWorkshop$WorkshopId")
try { $held = $lock.WaitOne(150000) } catch [Threading.AbandonedMutexException] { $held = $true }
try {
    $p = Start-Process -FilePath $SteamCmd -PassThru -NoNewWindow -ArgumentList `
        "+force_install_dir `"$bin`" +login anonymous +workshop_download_item 232090 $WorkshopId +quit"
    if (-not $p.WaitForExit($TimeoutSeconds * 1000)) { $p.Kill(); Write-Warning 'SteamCMD took too long and was stopped.' }
    if (-not (Test-Path (Join-Path $item 'BrewedPC\CDEvolved.u'))) { throw 'the item is not there after the download' }
    if ((Test-Path $cache) -and -not ((Test-SameFiles (Join-Path $item 'BrewedPC') (Join-Path $cache '0\BrewedPC')) -and
            (Test-SameFiles (Join-Path $item 'Localization') (Join-Path $ServerDir 'KFGame\Localization')))) {
        Remove-Item -LiteralPath $cache -Recurse -Force
        Write-Host 'CD Evolved was updated.'
    }
} catch {
    Write-Warning "CD Evolved could not be fetched or updated from the Workshop: $($_.Exception.Message)"
} finally {
    if ($held) { $lock.ReleaseMutex() }
}
