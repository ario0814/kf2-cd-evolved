<#
.SYNOPSIS
  Gathers what is needed to report a Killing Floor 2 / CD Evolved crash into one zip file (ROADMAP #31).

.DESCRIPTION
  Run it after a crash, on the PC that crashed (player) or on the server (admin, with -ServerDir).
  It finds the newest crash and writes one zip to attach to a bug report:

    summary.txt        what was found, in plain English: the crash time, the crash lines from the
                       log, the game and CD Evolved versions, the CD Evolved package files (size,
                       date, SHA-256), Windows version, CPU, RAM, GPU, and what was redacted.
    log-excerpt.txt    from the log of the crashing session: every CDHealth / CD / ScriptWarning /
                       Critical / Error / Exit line of the whole log (capped), then the last 400 lines.
    config\            the CD Evolved ini files (KFCDEvolved.ini, KFCDEvolved_LocalData.ini,
                       KFCDEvolvedStats.ini) and, for a server, PCServer-KFGame.ini and
                       PCServer-KFEngine.ini (LinuxServer-*.ini on Linux).
    dump\              the crash dump(s) of that crash, if each is smaller than -MaxDumpMB
                       (otherwise only their names and sizes are listed in summary.txt).

  Where it looks:
    Logs and dumps  <user folder>\Logs (Launch.log, Launch-backup-*.log, unreal-v*.dmp), the game's
                    Binaries\Win64 and %LOCALAPPDATA%\CrashDumps (Windows Error Reporting dumps).
                    The crash is the newest dump, or a newer log that ends in a crash. Its session log
                    is the one whose start time is in the dump's name (unreal-v<ver>-<start>.dmp),
                    else the log that was open at the dump time, else the newest one before it.
    Packages        <user folder>\Unpublished\BrewedPC, <user folder>\Published\BrewedPC,
                    <user folder>\Cache (Workshop), the game's KFGame\BrewedPC and
                    steamapps\workshop\content\232090; for a server KFGame\BrewedPC and KFGame\Cache.

  Privacy: before zipping, every text file is redacted:
    - values of AdminPassword=, GamePassword= and any other *Password*= key (also inside map URLs),
      and *Secret*, *Token*, *ApiKey*, *Webhook* values and Discord webhook URLs
    - the Windows user name (C:\Users\<name> becomes C:\Users\<user>, also "Init: User:")
    - the machine name ("Init: Computer:", "WinSock: I am")
    - Steam IDs (7656119... and 0x0110000..., STEAM_0:x:y, [U:1:x]) become <steamid-1>, <steamid-2>, ...
      (the same player keeps the same number), and the player names in KFCDEvolvedStats.ini's match
      records become <player>, unless -KeepSteamIds
    - public IP addresses (private and local ones are kept) and the player name in map URLs (?Name=)
  KFWeb.ini is never included, and KFCDEvolvedChat.ini (other players' chat) only with -IncludeChatLog.
  The crash dump is binary and cannot be redacted: it can hold paths with your user name and parts of
  the game's memory. Use -NoDump to leave it out.

  Nothing is uploaded anywhere: the script only writes the zip and prints its path.

.PARAMETER GameDir
  The KF2 game folder (with Binaries\Win64\KFGame.exe). Default: found from Steam's library folders,
  or from the log ("Init: Base directory").

.PARAMETER UserDir
  The KF2 user folder. Default: Documents\My Games\KillingFloor2\KFGame.

.PARAMETER ServerDir
  A dedicated server folder (with KFGame\Logs and KFGame\Config). Collects the server's crash instead
  of the client's.

.PARAMETER ConfigSubDir
  The -ConfigSubDir of the server instance (its ini files are in KFGame\Config\<ConfigSubDir>).

.PARAMETER OutFile
  The zip to write. Default: Desktop\CDEvolved-crash-<date>.zip.

.PARAMETER MaxDumpMB
  Dumps up to this size (MB, all dumps of the crash together) go into the zip. Default 200.

.PARAMETER KeepSteamIds
  Do not mask Steam IDs.

.PARAMETER IncludeChatLog
  Also include KFCDEvolvedChat.ini (it holds other players' chat).

.PARAMETER NoDump
  Do not put the crash dump in the zip (its name and size are still listed).

.EXAMPLE
  pwsh tools/Collect-CrashReport.ps1
  After a client crash: writes Desktop\CDEvolved-crash-<date>.zip.

.EXAMPLE
  pwsh tools/Collect-CrashReport.ps1 -ServerDir C:\kf2server -ConfigSubDir CDEvolved-2 -NoDump

.EXAMPLE
  pwsh tools/Collect-CrashReport.ps1 -ServerDir /home/steam/kf2server -OutFile ./crash.zip
#>
[CmdletBinding()]
param(
    [string]$GameDir = '',
    [string]$UserDir = '',
    [string]$ServerDir = '',
    [string]$ConfigSubDir = '',
    [string]$OutFile = '',
    [ValidateRange(0, 8192)] [int]$MaxDumpMB = 200,
    [switch]$KeepSteamIds,
    [switch]$IncludeChatLog,
    [switch]$NoDump
)

$ErrorActionPreference = 'Stop'
$Inv = [Globalization.CultureInfo]::InvariantCulture
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
# $IsWindows exists only from PowerShell 6; Windows PowerShell 5.1 runs only on Windows
$OnWindows = if ($PSVersionTable.PSVersion.Major -lt 6) { $true } else { [bool]$IsWindows }
$Latin1 = [Text.Encoding]::GetEncoding(28591)   # ::Latin1 needs .NET 5 (PowerShell 7); Windows PowerShell 5.1 runs this too
$PackageNames = @('CDEvolved.u', 'CDEvolvedUI.u', 'CDEvolvedCycles.u', 'CDEvolvedContent.u')
$TailLines = 400
$MaxMarkerLines = 3000
$Notes = [Collections.Generic.List[string]]::new()   # problems to mention in summary.txt

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
# reads a file the game may still have open
function Read-Shared([string]$Path, [long]$Offset = 0, [long]$Count = -1) {
    $fs = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
    try {
        if ($Offset -lt 0) { $Offset = [Math]::Max(0, $fs.Length + $Offset) }
        [void]$fs.Seek($Offset, [IO.SeekOrigin]::Begin)
        if ($Count -lt 0) { $Count = $fs.Length - $Offset }
        $buf = [byte[]]::new([Math]::Min($Count, $fs.Length - $Offset))
        $n = 0
        while ($n -lt $buf.Length) {
            $r = $fs.Read($buf, $n, $buf.Length - $n)
            if ($r -le 0) { break }
            $n += $r
        }
        return , $buf
    }
    finally { $fs.Dispose() }
}
function Copy-Shared([string]$From, [string]$To) {
    $src = [IO.File]::Open($From, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
    try {
        $dst = [IO.File]::Create($To)
        try { $src.CopyTo($dst) } finally { $dst.Dispose() }
    }
    finally { $src.Dispose() }
    (Get-Item -LiteralPath $To).LastWriteTime = (Get-Item -LiteralPath $From).LastWriteTime
}
# a text file's encoding from its BOM; files without one are read byte for byte (Latin1),
# so the game's ANSI / UTF-8 text goes back into the zip unchanged
function Get-TextEncoding([byte[]]$Bytes) {
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) { return [Text.UnicodeEncoding]::new($false, $true) }
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) { return [Text.UnicodeEncoding]::new($true, $true) }
    if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) { return [Text.UTF8Encoding]::new($true) }
    return $null
}
function Read-TextShared([string]$Path) {
    $b = Read-Shared $Path
    $enc = Get-TextEncoding $b
    if ($enc) { $pre = $enc.GetPreamble().Length; return $enc.GetString($b, $pre, $b.Length - $pre) }
    return $Latin1.GetString($b)
}
function Format-Size([long]$Bytes) {
    if ($Bytes -ge 1MB) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ('{0:N0} KB' -f ($Bytes / 1KB)) }
    return "$Bytes bytes"
}
function Format-Time($Time) { if ($null -eq $Time) { return '?' } return $Time.ToString('yyyy-MM-dd HH:mm:ss', $Inv) }
function Get-Files([string]$Dir, [string]$Filter, [switch]$Recurse) {
    if (-not $Dir -or -not (Test-Path -LiteralPath $Dir -PathType Container)) { return @() }
    return @(Get-ChildItem -LiteralPath $Dir -Filter $Filter -File -Recurse:$Recurse -ErrorAction SilentlyContinue)
}

# ---------------------------------------------------------------------------
# where to look
# ---------------------------------------------------------------------------
$IsServer = [bool]$ServerDir
if ($IsServer) {
    if (-not (Test-Path -LiteralPath $ServerDir -PathType Container)) { throw "Server folder not found: $ServerDir" }
    $ServerDir = (Resolve-Path -LiteralPath $ServerDir).Path
    $KFGameDir = Join-Path $ServerDir 'KFGame'
    if (-not (Test-Path -LiteralPath $KFGameDir)) { throw "$KFGameDir not found. -ServerDir must be the KF2 dedicated server folder (the one with KFGame and Binaries)." }
    if ($UserDir) { Write-Warning '-UserDir is ignored with -ServerDir.' }
    if (-not $GameDir) { $GameDir = $ServerDir }
    $ConfigDir = Join-Path $KFGameDir 'Config'
    if ($ConfigSubDir) {
        $ConfigDir = Join-Path $ConfigDir $ConfigSubDir
        if (-not (Test-Path -LiteralPath $ConfigDir)) { $Notes.Add("The config folder $ConfigDir does not exist (check -ConfigSubDir)."); Write-Warning "Config folder not found: $ConfigDir" }
    }
}
else {
    if ($ConfigSubDir) { Write-Warning '-ConfigSubDir is only used with -ServerDir.' }
    if (-not $UserDir) {
        $docs = [Environment]::GetFolderPath('MyDocuments')
        if (-not $docs) { $docs = $HOME }
        $UserDir = Join-Path $docs 'My Games/KillingFloor2/KFGame'
    }
    if (-not (Test-Path -LiteralPath $UserDir -PathType Container)) {
        throw "KF2 user folder not found: $UserDir. Give it with -UserDir, or use -ServerDir for a dedicated server."
    }
    $UserDir = (Resolve-Path -LiteralPath $UserDir).Path
    $KFGameDir = $UserDir
    $ConfigDir = Join-Path $UserDir 'Config'
}
$LogDir = Join-Path $KFGameDir 'Logs'

# Steam library folders (registry SteamPath + steamapps\libraryfolders.vdf)
function Get-SteamLibraries {
    $roots = [Collections.Generic.List[string]]::new()
    if ($OnWindows) {
        foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
            try {
                $p = Get-ItemProperty -LiteralPath $key -ErrorAction Stop
                foreach ($v in $p.SteamPath, $p.InstallPath) { if ($v) { $roots.Add($v) } }
            }
            catch { }
        }
        if (${env:ProgramFiles(x86)}) { $roots.Add((Join-Path ${env:ProgramFiles(x86)} 'Steam')) }
    }
    else {
        $roots.Add((Join-Path $HOME '.steam/steam')); $roots.Add((Join-Path $HOME '.local/share/Steam'))
    }
    $libs = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($r in $roots) {
        $r = [IO.Path]::GetFullPath($r)
        if (-not (Test-Path -LiteralPath $r -PathType Container)) { continue }
        [void]$libs.Add($r)
        $vdf = Join-Path $r 'steamapps/libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) {
                $lib = $m.Groups[1].Value -replace '\\\\', '\'
                if (Test-Path -LiteralPath $lib -PathType Container) { [void]$libs.Add([IO.Path]::GetFullPath($lib)) }
            }
        }
    }
    return @($libs)
}
$SteamLibs = @()
if (-not $IsServer) { $SteamLibs = Get-SteamLibraries }
if ($GameDir) {
    if (-not (Test-Path -LiteralPath $GameDir -PathType Container)) { throw "Game folder not found: $GameDir" }
    $GameDir = (Resolve-Path -LiteralPath $GameDir).Path
}
else {
    foreach ($lib in $SteamLibs) {
        $cand = Join-Path $lib 'steamapps/common/killingfloor2'
        if (Test-Path -LiteralPath (Join-Path $cand 'Binaries/Win64/KFGame.exe')) { $GameDir = $cand; break }
    }
}

# ---------------------------------------------------------------------------
# find the crash: the newest dump, or a newer log that ends in a crash
# ---------------------------------------------------------------------------
Write-Host "Looking for crashes in $LogDir"
$CrashPattern = '\] Critical: |ShutdownAfterError|appError called|Unhandled Exception|Crash in runnable thread|Fatal error'
$Logs = foreach ($f in (Get-Files $LogDir 'Launch*.log')) {
    $start = $null; $crashed = $false
    try {
        $head = $Latin1.GetString((Read-Shared $f.FullName 0 512))
        if ($head -match 'Log file open, (\d\d/\d\d/\d\d \d\d:\d\d:\d\d)') {
            $start = [datetime]::ParseExact($Matches[1], 'MM/dd/yy HH:mm:ss', $Inv)
        }
        $crashed = $Latin1.GetString((Read-Shared $f.FullName -Offset -65536)) -match $CrashPattern
    }
    catch { }
    [pscustomobject]@{ File = $f; Start = $start; End = $f.LastWriteTime; Crashed = $crashed }
}
$Logs = @($Logs | Sort-Object End -Descending)

$exeName = if ($IsServer) { 'KFServer' } else { 'KFGame' }
$dumpFiles = @(Get-Files $LogDir '*.dmp')
if ($GameDir) { $dumpFiles += Get-Files (Join-Path $GameDir 'Binaries/Win64') '*.dmp' }
if ($env:LOCALAPPDATA) { $dumpFiles += Get-Files (Join-Path $env:LOCALAPPDATA 'CrashDumps') "$exeName*.dmp" }
$Dumps = @($dumpFiles | Sort-Object LastWriteTime -Descending)

function Get-DumpSessionStart($Dump) {
    if ($Dump.Name -match '-(\d{4}\.\d\d\.\d\d-\d\d\.\d\d\.\d\d)\.dmp$') {
        return [datetime]::ParseExact($Matches[1], 'yyyy.MM.dd-HH.mm.ss', $Inv)
    }
    return $null
}
$newestDump = $Dumps | Select-Object -First 1
$newestCrashLog = $Logs | Where-Object Crashed | Select-Object -First 1
$CrashLog = $null; $CrashDumps = @(); $CrashTime = $null; $How = ''

if ($newestCrashLog -and (-not $newestDump -or $newestCrashLog.End -gt $newestDump.LastWriteTime.AddMinutes(10))) {
    # a crash newer than any dump (the dump was not written, or was deleted)
    $CrashLog = $newestCrashLog
    $CrashTime = $CrashLog.End
    $How = 'the newest log that ends in a crash (no crash dump of that session was found)'
}
elseif ($newestDump) {
    $CrashTime = $newestDump.LastWriteTime
    # the dumps written for this crash: the engine's minidump and Windows Error Reporting dumps
    $near = @($Dumps | Where-Object { [Math]::Abs(($_.LastWriteTime - $CrashTime).TotalMinutes) -le 3 })
    # 1. unreal-v<ver>-<yyyy.MM.dd-HH.mm.ss>.dmp: the name holds the session's start time
    foreach ($d in $near) {
        $s = Get-DumpSessionStart $d
        if (-not $s -or $d.Length -eq 0) { continue }
        $CrashLog = $Logs | Where-Object { $_.Start -and [Math]::Abs(($_.Start - $s).TotalSeconds) -le 2 } | Select-Object -First 1
        if ($CrashLog) { $How = 'the newest crash dump; its log has the start time in the engine dump''s name'; break }
    }
    # 2. the log that was open when the dump was written
    if (-not $CrashLog) {
        $CrashLog = $Logs | Where-Object { $_.Start -and $_.Start -le $CrashTime -and $_.End -ge $CrashTime.AddMinutes(-2) } |
            Sort-Object Start -Descending | Select-Object -First 1
        if ($CrashLog) { $How = 'the newest crash dump; its log is the one that was open at the dump time' }
    }
    # 3. the newest log written at or just before the dump
    if (-not $CrashLog) {
        $CrashLog = $Logs | Where-Object { $_.End -le $CrashTime.AddMinutes(2) } | Select-Object -First 1
        if ($CrashLog) { $How = 'the newest crash dump; its log is the newest one written before the dump (a guess)' }
    }
    if (-not $CrashLog) { $How = 'the newest crash dump; no log of that session was found' }
    # keep the dumps of this session only (an engine dump names its session's start time)
    $CrashDumps = @($near | Where-Object {
            $s = Get-DumpSessionStart $_
            -not $s -or -not $CrashLog -or -not $CrashLog.Start -or [Math]::Abs(($s - $CrashLog.Start).TotalSeconds) -le 2 })
}
elseif ($Logs.Count -gt 0) {
    $CrashLog = $Logs[0]
    $How = 'no crash dump or crashed log was found; this is the latest session'
    $Notes.Add('No crash was found. The report has the latest session''s log instead.')
}
else {
    $How = 'no logs were found'
    $Notes.Add("No logs were found in $LogDir.")
}
Write-Host "Crash: $How"
if ($CrashLog) { Write-Host "  log:  $($CrashLog.File.FullName)" }
foreach ($d in $CrashDumps) { Write-Host "  dump: $($d.FullName) ($(Format-Size $d.Length))" }

# ---------------------------------------------------------------------------
# staging folder
# ---------------------------------------------------------------------------
$Stage = Join-Path ([IO.Path]::GetTempPath()) "CDEvolved-crash-$Stamp-$PID"
New-Item -ItemType Directory -Path $Stage -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $Stage 'config') -Force | Out-Null

try {
    # -----------------------------------------------------------------------
    # log excerpt
    # -----------------------------------------------------------------------
    $LogInfo = [ordered]@{}
    $CrashLines = @()
    $HealthLines = @()
    if ($CrashLog) {
        $lines = $Latin1.GetString((Read-Shared $CrashLog.File.FullName)) -split "`r?`n"
        if ($lines.Count -gt 1 -and $lines[-1] -eq '') { $lines = $lines[0..($lines.Count - 2)] }
        $marker = '\] (CDHealth|CD|ScriptWarning|Critical|Error|Fatal|Exit): '
        $picked = [Collections.Generic.List[int]]::new()
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -notmatch $marker) { continue }
            $picked.Add($i)
            # the indented object / function lines under a ScriptWarning
            for ($j = $i + 1; $j -le [Math]::Min($i + 2, $lines.Count - 1) -and $lines[$j] -match '^\s'; $j++) { $picked.Add($j) }
        }
        $dropped = [Math]::Max(0, $picked.Count - $MaxMarkerLines)
        $sb = [Text.StringBuilder]::new()
        [void]$sb.AppendLine('CD Evolved crash report: log excerpt')
        [void]$sb.AppendLine("Log file:       $($CrashLog.File.FullName)")
        [void]$sb.AppendLine("Session start:  $(Format-Time $CrashLog.Start)    last written: $(Format-Time $CrashLog.End)")
        [void]$sb.AppendLine("Lines in log:   $($lines.Count)")
        [void]$sb.AppendLine('')
        $title = "==== CDHealth / CD / ScriptWarning / Critical / Error / Exit lines of the whole log: $($picked.Count) lines"
        if ($dropped -gt 0) { $title += ", only the last $MaxMarkerLines kept" }
        [void]$sb.AppendLine("$title ====")
        for ($k = $dropped; $k -lt $picked.Count; $k++) { [void]$sb.AppendLine(('{0,7}: {1}' -f ($picked[$k] + 1), $lines[$picked[$k]])) }
        [void]$sb.AppendLine('')
        $from = [Math]::Max(0, $lines.Count - $TailLines)
        [void]$sb.AppendLine("==== The last $($lines.Count - $from) lines of the log ====")
        for ($i = $from; $i -lt $lines.Count; $i++) { [void]$sb.AppendLine(('{0,7}: {1}' -f ($i + 1), $lines[$i])) }
        [IO.File]::WriteAllText((Join-Path $Stage 'log-excerpt.txt'), $sb.ToString(), $Latin1)

        foreach ($l in $lines | Select-Object -First 200) {
            if ($l -match 'Init: (Version|Changelist|Compiled \(64-bit\)|Command line|Base directory): ?(.*)$') { $LogInfo[$Matches[1]] = $Matches[2].Trim() }
        }
        $v = $lines | Where-Object { $_ -match '\] CD: .*Version (\S+) \(([^)]+)\) loaded' } | Select-Object -First 1
        if ($v -and $v -match 'Version (\S+) \(([^)]+)\) loaded') { $LogInfo['CD Evolved'] = "$($Matches[1]) ($($Matches[2]))" }
        $CrashLines = @($lines | Where-Object { $_ -match $CrashPattern } | Select-Object -First 60)
        $HealthLines = @($lines | Where-Object { $_ -match '\] CDHealth: ' } | Select-Object -Last 5)
        if (-not $GameDir -and $LogInfo['Base directory'] -and $LogInfo['Base directory'] -match '^(.*?)[\\/]Binaries[\\/]Win64') {
            if (Test-Path -LiteralPath $Matches[1]) { $GameDir = $Matches[1] }
        }
    }

    # -----------------------------------------------------------------------
    # config files
    # -----------------------------------------------------------------------
    $cfgNames = [Collections.Generic.List[string]]::new()
    foreach ($n in 'KFCDEvolved.ini', 'KFCDEvolved_LocalData.ini', 'KFCDEvolvedStats.ini') { $cfgNames.Add($n) }
    if ($IncludeChatLog) { $cfgNames.Add('KFCDEvolvedChat.ini') }
    if ($IsServer) { foreach ($p in 'PCServer', 'LinuxServer') { foreach ($n in 'KFGame', 'KFEngine') { $cfgNames.Add("$p-$n.ini") } } }
    $cfgRoot = Join-Path $KFGameDir 'Config'
    $Configs = [Collections.Generic.List[string]]::new()
    foreach ($n in $cfgNames) {
        $src = Join-Path $ConfigDir $n
        if (-not (Test-Path -LiteralPath $src) -and $ConfigDir -ne $cfgRoot) { $src = Join-Path $cfgRoot $n }   # not in the sub folder: the shared one
        if (-not (Test-Path -LiteralPath $src)) { continue }
        Copy-Shared $src (Join-Path $Stage "config/$n")
        $Configs.Add($src)
    }
    $leftOut = @('KFWeb.ini (WebAdmin password), always')
    if (-not $IncludeChatLog) { $leftOut += 'KFCDEvolvedChat.ini (other players'' chat), add -IncludeChatLog to include it' }

    # -----------------------------------------------------------------------
    # dumps
    # -----------------------------------------------------------------------
    $DumpRows = @()
    $budget = [long]$MaxDumpMB * 1MB
    if ($CrashDumps.Count -gt 0) { New-Item -ItemType Directory -Path (Join-Path $Stage 'dump') -Force | Out-Null }
    foreach ($d in $CrashDumps | Sort-Object Length) {
        $state = 'included'
        if ($NoDump) { $state = 'left out (-NoDump)' }
        elseif ($d.Length -eq 0) { $state = 'left out (empty file)' }
        elseif ($d.Length -gt $budget) { $state = "left out (bigger than -MaxDumpMB $MaxDumpMB, all dumps together)" }
        else {
            $name = $d.Name
            if (Test-Path -LiteralPath (Join-Path $Stage "dump/$name")) { $name = "$($d.BaseName)-$($DumpRows.Count)$($d.Extension)" }
            Copy-Shared $d.FullName (Join-Path $Stage "dump/$name")
            $budget -= $d.Length
        }
        $DumpRows += [pscustomobject]@{ File = $d; State = $state }
    }

    # -----------------------------------------------------------------------
    # packages
    # -----------------------------------------------------------------------
    $pkgRoots = @()
    if ($IsServer) {
        $pkgRoots += (Join-Path $KFGameDir 'BrewedPC'), (Join-Path $KFGameDir 'Cache')
    }
    else {
        $pkgRoots += (Join-Path $UserDir 'Unpublished/BrewedPC'), (Join-Path $UserDir 'Published/BrewedPC'), (Join-Path $UserDir 'Cache')
        if ($GameDir) { $pkgRoots += Join-Path $GameDir 'KFGame/BrewedPC' }
        foreach ($lib in $SteamLibs) { $pkgRoots += Join-Path $lib 'steamapps/workshop/content/232090' }
    }
    $Packages = foreach ($r in $pkgRoots | Select-Object -Unique) {
        foreach ($f in Get-Files $r 'CDEvolved*.u' -Recurse) {
            if ($PackageNames -notcontains $f.Name) { continue }
            $hash = try { (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant() } catch { '(could not read)' }
            [pscustomobject]@{ File = $f; Hash = $hash }
        }
    }
    $Packages = @($Packages | Sort-Object { $_.File.DirectoryName }, { $_.File.Name })

    # -----------------------------------------------------------------------
    # system
    # -----------------------------------------------------------------------
    $Sys = [ordered]@{}
    if ($OnWindows) {
        try {
            $os = Get-CimInstance Win32_OperatingSystem
            $Sys['OS'] = "$($os.Caption) $($os.OSArchitecture), version $($os.Version) (build $($os.BuildNumber))"
            $cs = Get-CimInstance Win32_ComputerSystem
            $Sys['RAM'] = '{0:N1} GB' -f ($cs.TotalPhysicalMemory / 1GB)
            $Sys['Free RAM at report time'] = '{0:N1} GB' -f ($os.FreePhysicalMemory * 1KB / 1GB)
            $cpu = @(Get-CimInstance Win32_Processor)
            $Sys['CPU'] = ($cpu | ForEach-Object { "$($_.Name.Trim()) ($($_.NumberOfCores) cores, $($_.NumberOfLogicalProcessors) threads)" }) -join '; '
            $gpu = @(Get-CimInstance Win32_VideoController)
            $Sys['GPU'] = ($gpu | ForEach-Object { "$($_.Name) (driver $($_.DriverVersion))" }) -join '; '
        }
        catch { $Notes.Add("Could not read the system information: $($_.Exception.Message)") }
    }
    else {
        $Sys['OS'] = [Runtime.InteropServices.RuntimeInformation]::OSDescription
        if (Test-Path /etc/os-release) {
            $pn = (Get-Content /etc/os-release | Where-Object { $_ -match '^PRETTY_NAME=' } | Select-Object -First 1) -replace '^PRETTY_NAME="?|"$', ''
            if ($pn) { $Sys['OS'] = "$pn ($($Sys['OS']))" }
        }
        if (Test-Path /proc/cpuinfo) {
            $cpuLines = Get-Content /proc/cpuinfo
            $model = ($cpuLines | Where-Object { $_ -match '^model name' } | Select-Object -First 1) -replace '^model name\s*:\s*', ''
            $Sys['CPU'] = "$model ($(@($cpuLines | Where-Object { $_ -match '^processor' }).Count) threads)"
        }
        if (Test-Path /proc/meminfo) {
            $mem = Get-Content /proc/meminfo
            foreach ($k in 'MemTotal', 'MemAvailable') {
                $l = $mem | Where-Object { $_ -match "^${k}:\s+(\d+)" } | Select-Object -First 1
                if ($l -and $l -match '(\d+)') { $Sys[$(if ($k -eq 'MemTotal') { 'RAM' } else { 'Free RAM at report time' })] = '{0:N1} GB' -f ([long]$Matches[1] * 1KB / 1GB) }
            }
        }
        $Sys['GPU'] = '(not read on this OS)'
    }
    $exe = if ($GameDir) { Join-Path $GameDir "Binaries/Win64/$exeName.exe" } else { '' }
    $ExeVersion = ''
    if ($exe -and (Test-Path -LiteralPath $exe)) {
        $vi = (Get-Item -LiteralPath $exe).VersionInfo
        $ExeVersion = "$exeName.exe file version $($vi.FileVersion), $(Format-Time (Get-Item -LiteralPath $exe).LastWriteTime)"
    }

    # -----------------------------------------------------------------------
    # summary.txt (redacted with the other files below)
    # -----------------------------------------------------------------------
    $S = [Text.StringBuilder]::new()
    function Add([string]$Line = '') { [void]$S.AppendLine($Line) }
    Add 'CD Evolved crash report'
    Add '======================='
    Add "Made:        $(Format-Time (Get-Date)) by tools/Collect-CrashReport.ps1"
    Add "Collected:   $(if ($IsServer) { "dedicated server $ServerDir$(if ($ConfigSubDir) { " (ConfigSubDir $ConfigSubDir)" })" } else { "game client, user folder $UserDir" })"
    Add "Game folder: $(if ($GameDir) { $GameDir } else { '(not found)' })"
    Add ''
    Add 'The crash'
    Add '---------'
    Add "Found from:  $How"
    if ($CrashTime) { Add "Crash time:  $(Format-Time $CrashTime)" }
    if ($CrashLog) {
        Add "Session log: $($CrashLog.File.Name), started $(Format-Time $CrashLog.Start), last written $(Format-Time $CrashLog.End)"
        Add "             (log-excerpt.txt has its CDHealth / CD / warning / error lines and its last $TailLines lines)"
    }
    if ($DumpRows.Count -eq 0) { Add 'Crash dump:  none found for this crash' }
    foreach ($r in $DumpRows) { Add "Crash dump:  $($r.File.FullName), $(Format-Size $r.File.Length), written $(Format-Time $r.File.LastWriteTime): $($r.State)" }
    if ($Dumps.Count -gt $CrashDumps.Count) { Add "             ($($Dumps.Count) dumps in all; older ones are not included)" }
    Add ''
    if ($CrashLines.Count -gt 0) {
        Add 'What the log says about the crash (Critical / error lines):'
        foreach ($l in $CrashLines) { Add "  $l" }
        Add ''
    }
    elseif ($CrashLog) { Add 'The log has no Critical / appError lines (the game may have been closed or killed without an error).'; Add '' }
    if ($HealthLines.Count -gt 0) {
        Add 'The last CD health lines before the end of the log:'
        foreach ($l in $HealthLines) { Add "  $l" }
        Add ''
    }
    Add 'Versions'
    Add '--------'
    foreach ($k in 'Version', 'Changelist', 'Compiled (64-bit)') { if ($LogInfo[$k]) { Add ('KF2 {0,-18} {1}' -f "${k}:", $LogInfo[$k]) } }
    if ($ExeVersion) { Add "KF2 executable:        $ExeVersion" }
    if ($LogInfo['CD Evolved']) { Add "CD Evolved (log):      $($LogInfo['CD Evolved'])" }
    if ($LogInfo['Command line']) { Add "Command line:          $($LogInfo['Command line'])" }
    Add ''
    Add 'CD Evolved packages found (size, date, SHA-256):'
    if ($Packages.Count -eq 0) { Add '  none found' }
    foreach ($p in $Packages) {
        Add "  $($p.File.FullName)"
        Add ('      {0:N0} bytes, {1}, {2}' -f $p.File.Length, (Format-Time $p.File.LastWriteTime), $p.Hash)
    }
    Add ''
    Add 'System'
    Add '------'
    foreach ($k in $Sys.Keys) { Add ('{0,-24} {1}' -f "${k}:", $Sys[$k]) }
    Add ''
    Add 'Files in this zip'
    Add '-----------------'
    Add 'summary.txt, log-excerpt.txt'
    foreach ($c in $Configs) { Add "config/$(Split-Path $c -Leaf)   (from $c)" }
    foreach ($r in $DumpRows | Where-Object State -eq 'included') { Add "dump/$($r.File.Name)" }
    Add "Left out: $($leftOut -join '; ')."
    if ($Notes.Count -gt 0) {
        Add ''
        Add 'Notes'
        Add '-----'
        foreach ($n in $Notes) { Add "- $n" }
    }
    [IO.File]::WriteAllText((Join-Path $Stage 'summary.txt'), $S.ToString(), [Text.UTF8Encoding]::new($true))

    # -----------------------------------------------------------------------
    # redaction of every text file
    # -----------------------------------------------------------------------
    $Counts = [ordered]@{
        'password / secret values'   = 0
        'Discord webhook URLs'       = 0
        'Windows user name'          = 0
        'machine name'               = 0
        'Steam IDs'                  = 0
        'player names'               = 0
        'public IP addresses'        = 0
        'player names in map URLs'   = 0
    }
    $SteamIdIndex = @{}
    $SteamBase = [uint64]76561197960265728
    function Get-SteamPlaceholder([uint64]$Id) {
        if (-not $SteamIdIndex.ContainsKey($Id)) { $SteamIdIndex[$Id] = $SteamIdIndex.Count + 1 }
        $Counts['Steam IDs']++
        return "<steamid-$($SteamIdIndex[$Id])>"
    }
    # the names as they appear in UTF-16 / UTF-8 text and, byte for byte, in ANSI / UTF-8 logs
    function Get-NameForms([string]$Name) {
        $forms = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $common = 'admin', 'administrator', 'user', 'users', 'steam', 'root', 'guest', 'player', 'server', 'owner', 'test', 'default', 'public', 'ubuntu', 'debian', 'container', 'localhost'
        if (-not $Name -or $Name.Length -lt 3 -or $common -contains $Name) { return @() }
        [void]$forms.Add($Name)
        [void]$forms.Add($Latin1.GetString([Text.Encoding]::UTF8.GetBytes($Name)))
        try {
            $ansi = [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.ANSICodePage)
            [void]$forms.Add($Latin1.GetString($ansi.GetBytes($Name)))
        }
        catch { }
        return @($forms | Sort-Object Length -Descending)
    }
    $UserForms = Get-NameForms ([Environment]::UserName)
    $MachineForms = Get-NameForms ([Environment]::MachineName)
    $SecretKey = '(?:password|passwd|secret|token|apikey|api_key|webhook)'

    # -replace with a script block needs PowerShell 6 or later; Windows PowerShell 5.1 (the watchdog,
    # most players) turns the block into text. This does the same in both: the block sees the match as $_,
    # and the match ignores case unless -CaseSensitive (as -replace and -creplace).
    function Edit-Matches([string]$Text, [string]$Pattern, [scriptblock]$Block, [switch]$CaseSensitive) {
        $opts = if ($CaseSensitive) { [Text.RegularExpressions.RegexOptions]::None } else { [Text.RegularExpressions.RegexOptions]::IgnoreCase }
        $evaluator = [Text.RegularExpressions.MatchEvaluator] { param($m) [string]($m | ForEach-Object -Process $Block) }
        return [regex]::new($Pattern, $opts).Replace($Text, $evaluator)
    }

    function Protect-Text([string]$Text) {
        # Discord webhooks anywhere
        $Text = Edit-Matches $Text '(?i)(https?://(?:ptb\.|canary\.)?discord(?:app)?\.com/api/webhooks/)[^\s"''<>]+' {
            $Counts['Discord webhook URLs']++; $_.Groups[1].Value + '<redacted>' }
        # ini lines: Key=value where the key has password / secret / token / ...
        $Text = Edit-Matches $Text "(?im)^([ \t]*[^=\r\n;]*?$SecretKey[^=\r\n]*=)([^\r\n]*)$" {
            $v = $_.Groups[2].Value.Trim()
            if ($v -eq '' -or $v -match '^(?i:true|false|<redacted>)$') { $_.Value }
            else { $Counts['password / secret values']++; $_.Groups[1].Value + '<redacted>' } }
        # inside URLs and command lines: ?AdminPassword=xyz
        $Text = Edit-Matches $Text "(?i)(\b\w*$SecretKey\w*=)(?!<redacted>)([^?&\s""',;]+)" {
            if ($_.Groups[2].Value -match '^(?i:true|false)$') { $_.Value }
            else { $Counts['password / secret values']++; $_.Groups[1].Value + '<redacted>' } }
        # user name in paths, and the log's "Init: User:"
        $Text = Edit-Matches $Text '(?i)\b([a-z]:(?:\\{1,2}|/)Users(?:\\{1,2}|/))(?!<user>|Public\b|Default\b|All Users\b)([^\\/\r\n"''<>|:*?]+)' {
            $Counts['Windows user name']++; $_.Groups[1].Value + '<user>' }
        $Text = Edit-Matches $Text '(/home/)(?!<user>)([^/\s"'']+)' { $Counts['Windows user name']++; $_.Groups[1].Value + '<user>' } -CaseSensitive
        $Text = Edit-Matches $Text '(?m)(Init: User: )(?!<user>)(\S.*?)(\r?)$' { $Counts['Windows user name']++; $_.Groups[1].Value + '<user>' + $_.Groups[3].Value } -CaseSensitive
        foreach ($f in $UserForms) {
            $Text = Edit-Matches $Text "(?i)(?<![a-z0-9_])$([regex]::Escape($f))(?![a-z0-9_])" { $Counts['Windows user name']++; '<user>' }
        }
        # machine name
        $Text = Edit-Matches $Text '(?m)(Init: Computer: )(?!<pc>)(\S.*?)(\r?)$' { $Counts['machine name']++; $_.Groups[1].Value + '<pc>' + $_.Groups[3].Value } -CaseSensitive
        $Text = Edit-Matches $Text '(WinSock: I am )(?!<pc>)(\S+)' { $Counts['machine name']++; $_.Groups[1].Value + '<pc>' } -CaseSensitive
        foreach ($f in $MachineForms) {
            $Text = Edit-Matches $Text "(?i)(?<![a-z0-9_])$([regex]::Escape($f))(?![a-z0-9_])" { $Counts['machine name']++; '<pc>' }
        }
        # Steam IDs
        if (-not $KeepSteamIds) {
            # (also right after a URL-encoded character such as %22, as in KFCDEvolvedStats.ini)
            $Text = Edit-Matches $Text '(?:(?<!\d)|(?<=%[0-9a-fA-F]{2}))7656119\d{10}(?!\d)' { Get-SteamPlaceholder ([uint64]$_.Value) }
            $Text = Edit-Matches $Text '(?i)(?:(?<![0-9a-z])|(?<=%[0-9a-f]{2}))0x(0?110000[0-9a-f]{9})(?![0-9a-f])' { Get-SteamPlaceholder ([Convert]::ToUInt64($_.Groups[1].Value, 16)) }
            $Text = Edit-Matches $Text '(?i)\bSTEAM_[0-5]:([01]):(\d+)\b' { Get-SteamPlaceholder ($SteamBase + [uint64]$_.Groups[2].Value * [uint64]2 + [uint64]$_.Groups[1].Value) }
            $Text = Edit-Matches $Text '\[U:1:(\d+)\]' { Get-SteamPlaceholder ($SteamBase + [uint64]$_.Groups[1].Value) }
            # player names next to them in the match records ("name": "...", URL-encoded in the ini)
            $Text = Edit-Matches $Text '(?i)((?:%22|")name(?:%22|")\s*(?:%3A|:)\s*(?:%22|"))(?!<player>)(.*?)(%22|")' {
                $Counts['player names']++; $_.Groups[1].Value + '<player>' + $_.Groups[3].Value }
        }
        # public IPv4 addresses (version numbers and private / local addresses are kept)
        $src = $Text
        $Text = Edit-Matches $Text '(?<![\d.])(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})(?![\d.])' {
            $o = @([int]$_.Groups[1].Value, [int]$_.Groups[2].Value, [int]$_.Groups[3].Value, [int]$_.Groups[4].Value)
            $before = $src.Substring([Math]::Max(0, $_.Index - 24), [Math]::Min(24, $_.Index))
            $keep = ($o | Where-Object { $_ -gt 255 }) -or $before -match '(?i)version|build|\bv$' -or
                $o[0] -in 0, 10, 127 -or $o[0] -ge 224 -or ($o[0] -eq 169 -and $o[1] -eq 254) -or
                ($o[0] -eq 172 -and $o[1] -ge 16 -and $o[1] -le 31) -or ($o[0] -eq 192 -and $o[1] -eq 168) -or
                ($o[0] -eq 100 -and $o[1] -ge 64 -and $o[1] -le 127)
            if ($keep) { $_.Value } else { $Counts['public IP addresses']++; '<ip>' } }
        # the player's name in map URLs (?Name=...)
        $Text = Edit-Matches $Text '(?i)([?&]Name=)(?!Player\b|<name>)([^?&\s"]+)' { $Counts['player names in map URLs']++; $_.Groups[1].Value + '<name>' }
        return $Text
    }

    foreach ($f in Get-ChildItem -LiteralPath $Stage -Recurse -File | Where-Object { $_.Extension -ne '.dmp' }) {
        $b = [IO.File]::ReadAllBytes($f.FullName)
        $enc = Get-TextEncoding $b
        if ($enc) { $pre = $enc.GetPreamble().Length; $text = $enc.GetString($b, $pre, $b.Length - $pre) }
        else { $enc = $Latin1; $text = $Latin1.GetString($b) }
        $new = Protect-Text $text
        if ($new -ne $text) {
            $out = [Collections.Generic.List[byte]]::new()
            $out.AddRange([byte[]]$enc.GetPreamble())
            $out.AddRange([byte[]]$enc.GetBytes($new))
            [IO.File]::WriteAllBytes($f.FullName, $out.ToArray())
        }
    }

    $R = [Text.StringBuilder]::new()
    [void]$R.AppendLine('')
    [void]$R.AppendLine('Redacted before zipping (counts only)')
    [void]$R.AppendLine('-------------------------------------')
    foreach ($k in $Counts.Keys) { [void]$R.AppendLine(('{0,-28} {1}' -f "${k}:", $Counts[$k])) }
    if (-not $KeepSteamIds) { [void]$R.AppendLine("(the Steam IDs belong to $($SteamIdIndex.Count) player(s); each keeps its own <steamid-N>)") }
    else { [void]$R.AppendLine('(Steam IDs were kept: -KeepSteamIds)') }
    [void]$R.AppendLine('The crash dump is binary and is not redacted; it can contain paths with the user name.')
    [IO.File]::AppendAllText((Join-Path $Stage 'summary.txt'), $R.ToString(), [Text.UTF8Encoding]::new($false))

    # -----------------------------------------------------------------------
    # zip
    # -----------------------------------------------------------------------
    if (-not $OutFile) {
        $desk = [Environment]::GetFolderPath('Desktop')
        if (-not $desk -or -not (Test-Path -LiteralPath $desk)) { $desk = (Get-Location).Path }
        $OutFile = Join-Path $desk "CDEvolved-crash-$Stamp.zip"
    }
    # (GetFullPath with a base folder needs .NET Core: combine first, as Windows PowerShell 5.1 has only the one-argument form)
    $OutFile = [IO.Path]::GetFullPath([IO.Path]::Combine((Get-Location).Path, $OutFile))
    $outDir = Split-Path $OutFile -Parent
    if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
    Compress-Archive -Path (Join-Path $Stage '*') -DestinationPath $OutFile -CompressionLevel Optimal -Force

    Write-Host ''
    Write-Host 'Redacted (counts only):'
    foreach ($k in $Counts.Keys) { Write-Host ('  {0,-28} {1}' -f "${k}:", $Counts[$k]) }
    if ($DumpRows | Where-Object State -eq 'included') { Write-Host '  The crash dump is binary and is not redacted (use -NoDump to leave it out).' }
    Write-Host "Left out: $($leftOut -join '; ')."
    Write-Host ''
    Write-Host "Wrote $OutFile ($(Format-Size (Get-Item -LiteralPath $OutFile).Length))"
    Write-Host 'Nothing was uploaded. Attach this zip to your bug report.'
}
finally {
    Remove-Item -LiteralPath $Stage -Recurse -Force -ErrorAction SilentlyContinue
}
