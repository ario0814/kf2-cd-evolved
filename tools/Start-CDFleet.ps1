<#
.SYNOPSIS
  Fleet page (ROADMAP #76): watches several CD Evolved servers from this PC, read only.

.DESCRIPTION
  Asks each server's status API (#48) every -PollSeconds and shows them on one page at
  http://localhost:<port>/, which only this PC can open.  Nothing is changed on a server:
  starting, updating and settings stay with the watchdog (Watch-CDServer.ps1) and the WebAdmin.

  The servers are in CDEvolved-Fleet.json next to this script (or -Config).  The first start
  writes an example.  For each server:
    name          shown on the page
    url           its WebAdmin address, such as http://127.0.0.1:8080
    token         StatusToken of [CDEvolved.CD_StatsWeb] in the server's KFCDEvolved.ini
    serverDir     only for a server on this PC: its folder.  Adds the watchdog's last lines and
                  crash reports, and the token is read from its ini when token is empty
    instance      the watchdog's number for it (1), configSubDir: its folder under KFGame\Config
    allowHttp     true to send the token to a public address without https

  CPU and memory are shown for a server that runs on this PC.  Tokens stay in this process:
  the page and the log never get them.  A token goes only to the server's own address, and not
  over plain http to a public address unless allowHttp says so.

  Close the window or press Ctrl+C to stop.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File Start-CDFleet.ps1
#>
[CmdletBinding()]
param(
    [string]$Config = '',
    [int]$Port = 0,
    [ValidateRange(0, 600)] [int]$PollSeconds = 0,
    [switch]$NoBrowser,
    # Ask every server once, write the page's data and return (for testing).
    [switch]$Once
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Net.Http
if (-not $Config) { $Config = Join-Path $PSScriptRoot 'CDEvolved-Fleet.json' }
$pageDir = Join-Path $PSScriptRoot 'fleet'

if (-not (Test-Path -LiteralPath $Config)) {
    @'
{
  "port": 8790,
  "pollSeconds": 10,
  "servers": [
    { "name": "Server 1", "url": "http://127.0.0.1:8080", "token": "", "serverDir": "C:\\kf2server", "instance": 1 }
  ]
}
'@ | Set-Content -LiteralPath $Config -Encoding UTF8
    Write-Host "Wrote an example to $Config. Put your servers there and start again."
    return
}
$cfg = Get-Content -LiteralPath $Config -Raw -Encoding UTF8 | ConvertFrom-Json
if ($Port -le 0) { $Port = if ($cfg.port) { [int]$cfg.port } else { 8790 } }
if ($PollSeconds -le 0) { $PollSeconds = if ($cfg.pollSeconds) { [math]::Max(3, [int]$cfg.pollSeconds) } else { 10 } }
$list = @($cfg.servers | Where-Object { $_ -and $_.url })
if ($list.Count -eq 0) { throw "No servers in $Config." }

function Get-IniValue([string]$Path, [string]$Section, [string]$Key) {
    if (-not (Test-Path -LiteralPath $Path)) { return '' }
    $in = $false
    foreach ($line in Get-Content -LiteralPath $Path) {
        if ($line -match '^\s*\[(.+)\]\s*$') { $in = ($Matches[1] -eq $Section); continue }
        if ($in -and $line -match ('^\s*' + [regex]::Escape($Key) + '\s*=\s*(.*?)\s*$')) { return $Matches[1] }
    }
    return ''
}

# this PC or a private network: 10/8, 172.16/12, 192.168/16, fc00::/7, link-local, or a name without dots
function Test-PrivateHost([uri]$Uri) {
    if ($Uri.IsLoopback) { return $true }
    $ip = $null
    if ([Net.IPAddress]::TryParse($Uri.DnsSafeHost, [ref]$ip)) {
        $b = $ip.GetAddressBytes()
        if ($b.Length -eq 4) {
            return ($b[0] -eq 10) -or ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or ($b[0] -eq 192 -and $b[1] -eq 168) -or ($b[0] -eq 169 -and $b[1] -eq 254)
        }
        return (($b[0] -band 0xFE) -eq 0xFC) -or $ip.IsIPv6LinkLocal
    }
    return $Uri.DnsSafeHost -notmatch '\.'
}

$handler = New-Object System.Net.Http.HttpClientHandler
$handler.AllowAutoRedirect = $false      # a redirect must not carry the token elsewhere
$http = New-Object System.Net.Http.HttpClient($handler)
$http.Timeout = [TimeSpan]::FromSeconds(8)
$http.MaxResponseContentBufferSize = 2MB
$http.DefaultRequestHeaders.ConnectionClose = $true

$servers = @(foreach ($c in $list) {
    $uri = $null
    $problem = ''
    if (-not [uri]::TryCreate([string]$c.url, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -notin 'http', 'https') { $problem = 'url' }
    $dir = [string]$c.serverDir
    $conf = if ($dir) { Join-Path $dir ('KFGame\Config' + $(if ($c.configSubDir) { "\$($c.configSubDir)" } else { '' })) } else { '' }
    $token = [string]$c.token
    if (-not $token -and $conf) { $token = Get-IniValue (Join-Path $conf 'KFCDEvolved.ini') 'CDEvolved.CD_StatsWeb' 'StatusToken' }
    if (-not $problem -and -not $token) { $problem = 'token' }
    if (-not $problem -and $uri.Scheme -eq 'http' -and -not $c.allowHttp -and -not (Test-PrivateHost $uri)) { $problem = 'insecure' }
    [pscustomobject]@{
        Name = if ($c.name) { [string]$c.name } else { [string]$c.url }
        Base = if ($uri) { $uri.GetLeftPart([UriPartial]::Authority) } else { '' }
        Uri = $uri; Token = $token; Dir = $dir; Instance = if ($c.instance) { [int]$c.instance } else { 1 }
        Problem = $problem; Task = $null; Asked = [datetime]::MinValue; Error = $problem; Data = $null; LastOk = $null
        Hist = New-Object System.Collections.ArrayList
        ProcId = 0; ProcLook = [datetime]::MinValue; CpuMs = 0.0; CpuAt = $null; Cpu = $null; Mem = $null; Up = $null
    }
})

function Start-Ask($s) {
    $s.Asked = Get-Date
    if ($s.Problem) { return }
    try { $s.Task = $http.GetStringAsync($s.Base + '/cdstats/api/status?token=' + [uri]::EscapeDataString($s.Token)) }
    catch { $s.Task = $null; $s.Error = 'offline' }
}

# The answer, sorted into a few words for the page; an exception's own text could hold the address with the token
function Complete-Ask($s) {
    $task = $s.Task
    $s.Task = $null
    if ($task.Status -ne 'RanToCompletion') {
        $text = ''
        $e = $task.Exception
        while ($e) { $text += ' ' + $e.Message; $e = $e.InnerException }
        # the status API answers 404 to a wrong or missing token
        $s.Error = if ($text -match '\b404\b') { 'token' } elseif ($text -match '\b[345]\d\d\b') { 'answer' } else { 'offline' }
        return
    }
    try { $d = $task.Result | ConvertFrom-Json } catch { $s.Error = 'answer'; return }
    if ($null -eq $d -or $null -eq $d.running) { $s.Error = 'answer'; return }
    $s.Data = $d
    $s.Error = ''
    $s.LastOk = Get-Date
    $p = @($d.perf) | Select-Object -First 1
    [void]$s.Hist.Add(@{ tick = $(if ($p) { $p.tickRate } else { $null }); players = @($d.players | Where-Object { $_ }).Count })
    while ($s.Hist.Count -gt 60) { $s.Hist.RemoveAt(0) }
}

# CPU (of the whole PC) and memory of the server's process, for a server on this PC
function Update-Process($s) {
    if (-not $s.Uri -or -not $s.Uri.IsLoopback) { return }
    $proc = if ($s.ProcId) { Get-Process -Id $s.ProcId -ErrorAction SilentlyContinue } else { $null }
    if (-not $proc) {
        $s.ProcId = 0; $s.Cpu = $null; $s.Mem = $null; $s.CpuAt = $null; $s.Up = $null
        if (((Get-Date) - $s.ProcLook).TotalSeconds -lt 30 -or -not (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue)) { return }
        $s.ProcLook = Get-Date
        $c = @(Get-NetTCPConnection -State Listen -LocalPort $s.Uri.Port -ErrorAction SilentlyContinue) | Select-Object -First 1
        if (-not $c) { return }
        $proc = Get-Process -Id $c.OwningProcess -ErrorAction SilentlyContinue
        if (-not $proc -or $proc.ProcessName -notmatch '^KF') { return }
        $s.ProcId = $proc.Id
    }
    $now = Get-Date
    try {
        $ms = $proc.TotalProcessorTime.TotalMilliseconds
        if ($s.CpuAt) { $s.Cpu = [math]::Round(100 * ($ms - $s.CpuMs) / [math]::Max(1, ($now - $s.CpuAt).TotalMilliseconds) / [Environment]::ProcessorCount, 1) }
        $s.CpuMs = $ms
        $s.CpuAt = $now
        $s.Mem = [math]::Round($proc.WorkingSet64 / 1MB)
        $s.Up = [int]($now - $proc.StartTime).TotalMinutes
    } catch { }
}

function Get-Watchdog($s) {
    if (-not $s.Dir) { return $null }
    $log = Join-Path $s.Dir "CDEvolved-$($s.Instance)-watchdog.log"
    $rep = Join-Path $s.Dir 'CDEvolved-crash-reports'
    $since = (Get-Date).AddDays(-7)
    return @{
        lines = @(if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 5 -Encoding UTF8 | ForEach-Object { [string]$_ } })
        crashes = @(if (Test-Path -LiteralPath $rep) { Get-ChildItem -LiteralPath $rep -Filter "crash-$($s.Instance)-*.zip" | Where-Object { $_.LastWriteTime -gt $since } }).Count
    }
}

function Get-FleetJson {
    $now = Get-Date
    $out = @(foreach ($s in $servers) {
        @{
            name = $s.Name; admin = $(if ($s.Base) { $s.Base + '/ServerAdmin' } else { '' }); error = $s.Error
            age = $(if ($s.LastOk) { [int]($now - $s.LastOk).TotalSeconds } else { $null })
            status = $s.Data; hist = @($s.Hist); local = [bool]($s.Uri -and $s.Uri.IsLoopback)
            cpu = $s.Cpu; memMB = $s.Mem; upMin = $s.Up; watchdog = Get-Watchdog $s
        }
    })
    return @{ poll = $PollSeconds; servers = $out } | ConvertTo-Json -Depth 8 -Compress
}

if ($Once) {
    foreach ($s in $servers) { Start-Ask $s }
    foreach ($s in $servers) {
        if ($s.Task) { try { [void]$s.Task.Wait(9000) } catch { }; Complete-Ask $s }
        Update-Process $s
    }
    Get-FleetJson
    return
}

$files = @{
    '/' = @('index.html', 'text/html; charset=utf-8')
    '/fleet.js' = @('fleet.js', 'text/javascript; charset=utf-8')
    '/fleet.css' = @('fleet.css', 'text/css; charset=utf-8')
}
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "CD Evolved fleet page: http://localhost:$Port/  ($($servers.Count) servers, every $PollSeconds s). Ctrl+C stops it."
foreach ($s in $servers) { if ($s.Problem) { Write-Host "  $($s.Name): not asked ($($s.Problem))" } }
if (-not $NoBrowser) { Start-Process "http://localhost:$Port/" }

function Send-Reply($ctx) {
    $res = $ctx.Response
    try {
        $path = $ctx.Request.Url.AbsolutePath
        $res.Headers.Add('Cache-Control', 'no-store')
        $res.Headers.Add('X-Content-Type-Options', 'nosniff')
        $res.Headers.Add('X-Frame-Options', 'DENY')
        $res.Headers.Add('Content-Security-Policy', "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'")
        $bytes = [byte[]]@()
        if (-not $ctx.Request.IsLocal -or $ctx.Request.HttpMethod -ne 'GET') { $res.StatusCode = 403 }
        elseif ($path -eq '/api/fleet') {
            $res.ContentType = 'application/json; charset=utf-8'
            $bytes = [Text.Encoding]::UTF8.GetBytes((Get-FleetJson))
        }
        elseif ($files.ContainsKey($path)) {
            $res.ContentType = $files[$path][1]
            $bytes = [IO.File]::ReadAllBytes((Join-Path $pageDir $files[$path][0]))
        }
        else { $res.StatusCode = 404 }
        $res.ContentLength64 = $bytes.Length
        if ($bytes.Length) { $res.OutputStream.Write($bytes, 0, $bytes.Length) }
    } catch { } finally { try { $res.Close() } catch { } }
}

try {
    $ctxTask = $listener.GetContextAsync()
    while ($true) {
        if ($ctxTask.Wait(200)) {
            Send-Reply $ctxTask.Result
            $ctxTask = $listener.GetContextAsync()
        }
        foreach ($s in $servers) {
            if ($s.Task) {
                if ($s.Task.IsCompleted) { Complete-Ask $s; Update-Process $s }
            }
            elseif (((Get-Date) - $s.Asked).TotalSeconds -ge $PollSeconds) { Start-Ask $s }
        }
    }
} finally {
    $listener.Stop()
    $http.Dispose()
}
