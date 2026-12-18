<#
.SYNOPSIS
  Generates CDEvolved\Classes\CD_GuideWebFiles.uc: the guide for new players
  (page\guide.html) and the chat command list (page\commands.html) with the
  files they load, for the server to serve at /cdguide.

.DESCRIPTION
  Works like Make-StatsWeb.ps1: every file is made ASCII (JavaScript \uXXXX,
  CSS \XXXX, HTML &#N;), then every character outside a small safe set becomes
  %uXXXX so the text can sit in a defaultproperties string, split into parts of
  at most 900 characters (the parts of one file follow each other).

  Served paths:
    index.html     page\guide.html
    commands.html  page\commands.html
    and every css/js file they load, under the same relative path as in page\
    (tierlist/tierlist.css, shell/i18n.js, commands/..., guide/...).

  The two pages are made to stand on their own: the frame's files
  (shell/embed.js, shell/shell.css) are left out, <html> gets data-standalone
  (the page shows its own language switch and hides the links to tools the
  server does not have), links to guide.html point to index.html, and the
  files they load get ?v=<version> so a browser asks again after an update.
  The language comes from ?lang=xx (en, ja, zh-CN, zh-TW, ko, ru or the KF2
  folder names INT, JPN, CHN, CHT, KOR, RUS), then the visitor's saved choice,
  then English.

  Build-CD.ps1 runs this before compiling.  Do not edit CD_GuideWebFiles.uc by
  hand: change the files under page\ and build again.

.EXAMPLE
  .\tools\Make-GuideWeb.ps1
#>
[CmdletBinding()]
param(
    [string]$RepoRoot = (Split-Path $PSScriptRoot -Parent)
)

$ErrorActionPreference = 'Stop'
$Page = Join-Path $RepoRoot 'page'
$Out = Join-Path $RepoRoot 'CDEvolved\Classes\CD_GuideWebFiles.uc'
$MaxChunk = 900

# served path -> file under page\  (the pages first, then what they load)
$Files = [ordered]@{
    'index.html'               = 'guide.html'
    'commands.html'            = 'commands.html'
    'tierlist/tierlist.css'    = 'tierlist\tierlist.css'
    'shell/i18n.js'            = 'shell\i18n.js'
    'commands/commands.css'    = 'commands\commands.css'
    'commands/data.js'         = 'commands\data.js'
    'commands/i18n.js'         = 'commands\i18n.js'
    'commands/app.js'          = 'commands\app.js'
    'guide/guide.css'          = 'guide\guide.css'
    'guide/i18n.js'            = 'guide\i18n.js'
    'guide/guide.js'           = 'guide\guide.js'
}
$Pages = @('index.html', 'commands.html')

function Read-Text([string]$Rel) {
    $t = [IO.File]::ReadAllText((Join-Path $Page $Rel), [Text.Encoding]::UTF8)
    if ($t.Length -gt 0 -and $t[0] -eq [char]0xFEFF) { $t = $t.Substring(1) }
    return $t.Replace("`r`n", "`n")
}

# Non-ASCII characters as escapes of the file's own language
$nonAscii = [regex]'[^\u0000-\u007F]'
function ConvertTo-Ascii([string]$Text, [string]$Kind) {
    # one regex pass instead of a script loop over every character
    $fmt = switch ($Kind) { 'js' { '\u{0:x4}' } 'css' { '\{0:x} ' } default { '&#{0};' } }
    return $nonAscii.Replace($Text, [Text.RegularExpressions.MatchEvaluator]{ param($m) $fmt -f [int]$m.Value[0] })
}

$texts = [ordered]@{}
foreach ($kv in $Files.GetEnumerator()) {
    $kind = [IO.Path]::GetExtension($kv.Key).TrimStart('.')
    $texts[$kv.Key] = ConvertTo-Ascii (Read-Text $kv.Value) $kind
}

# Version: hash of everything but the pages, which name it
$sha = [Security.Cryptography.SHA1]::Create()
$all = ($texts.Keys | Where-Object { $Pages -notcontains $_ } | ForEach-Object { $texts[$_] }) -join "`n"
$Version = (($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($all)) | Select-Object -First 4 | ForEach-Object { $_.ToString('x2') }) -join '')

foreach ($p in $Pages) {
    $html = $texts[$p]
    # the frame (page\shell) is not served: keep only the shared language file
    $html = [regex]::Replace($html, '(?m)^[ \t]*<(?:link|script)[^>]*"shell/(?!i18n\.js)[^"]*"[^>]*>(?:</script>)?\r?\n', '')
    $html = [regex]::Replace($html, '<html lang="([^"]*)">', '<html lang="$1" data-standalone>')
    if ($html -notmatch 'data-standalone') { throw "$p has no <html lang=""..""> tag." }
    if ($html -match '"shell/(?!i18n\.js)') { throw "$p still refers to frame files under shell/." }
    if ($html -notmatch '"shell/i18n\.js"') { throw "$p does not load shell/i18n.js." }
    # the guide is the index of /cdguide
    $html = [regex]::Replace($html, 'href="guide\.html(#[^"]*)?"', { param($m) 'href="index.html' + $m.Groups[1].Value + '"' })
    $html = [regex]::Replace($html, '(src|href)="((?:tierlist|shell|commands|guide)/[^"?]+)"', { param($m) $m.Groups[1].Value + '="' + $m.Groups[2].Value + '?v=' + $Version + '"' })
    # every file a page loads must be packed
    foreach ($m in [regex]::Matches($html, '(?:src|href)="([a-z]+/[^"?]+)\?v=')) {
        if (-not $texts.Contains($m.Groups[1].Value)) { throw "$p loads $($m.Groups[1].Value), which is not packed." }
    }
    $texts[$p] = $html
}

# Every character outside the safe set becomes %uXXXX (one regex pass), then the text is cut into
# parts of at most $MaxChunk characters without splitting a %uXXXX token.
$unsafe = [regex]'[^A-Za-z0-9 .:!?''_\-+*#@,;=()<>&|^~\[\]]'
$enc = [Text.RegularExpressions.MatchEvaluator]{ param($m) '%u{0:X4}' -f [int]$m.Value[0] }
$lines = [Collections.Generic.List[string]]::new()
$n = 0
foreach ($kv in $texts.GetEnumerator()) {
    $s = $unsafe.Replace($kv.Value, $enc)
    $i = 0
    while ($i -lt $s.Length) {
        $len = [Math]::Min($MaxChunk, $s.Length - $i)
        if ($i + $len -lt $s.Length) {
            # '%' only ever starts a token, and a token cut here starts within the last 5 characters
            $p = $s.LastIndexOf('%', $i + $len - 1, [Math]::Min(5, $len))
            if ($p -ge $i) { $len = $p - $i }
        }
        $lines.Add("`tPartFile($n)=""$($kv.Key)""")
        $lines.Add("`tPartText($n)=""$($s.Substring($i, $len))""")
        $n++
        $i += $len
    }
}

$header = @"
// Generated by tools/Make-GuideWeb.ps1 from page/guide.html, page/commands.html
// and the files they load.  Do not edit: change those files and build again
// (Build-CD.ps1 runs the script).
//
// PartFile(i) is the served path of part i (index.html is the guide), PartText(i)
// its text with %uXXXX for every character outside a safe set.  The parts of one
// file follow each other.

class CD_GuideWebFiles extends Object
	abstract;

var string Version;
var array<string> PartFile;
var array<string> PartText;

defaultproperties
{
	Version="$Version"
"@
$body = $header.Replace("`r`n", "`n") + "`n" + ($lines -join "`n") + "`n}`n"
$body = $body.Replace("`n", "`r`n")
$old = if (Test-Path $Out) { [IO.File]::ReadAllText($Out) } else { '' }
if ($old -ne $body) {
    [IO.File]::WriteAllText($Out, $body, [Text.UTF8Encoding]::new($false))
    Write-Host "Make-GuideWeb: wrote $Out ($n parts, version $Version)"
} else {
    Write-Host "Make-GuideWeb: $Out is up to date"
}
