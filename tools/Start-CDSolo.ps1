<#
.SYNOPSIS
  Starts a solo CD Evolved match: pick the map, difficulty and length, and the
  game opens straight into it. No console, no server.

.DESCRIPTION
  Finds Killing Floor 2 through Steam and starts KFGame.exe with
  KF-<map>?Game=CDEvolved.CD_Survival?Difficulty=<n>?GameLength=<n>.
  The last choice is kept in CDEvolved-Solo.json next to this script.
  If the game cannot be found, it falls back to a steam://run link (Steam then
  asks once whether to start the game with these options).

  Run it by double-clicking CDEvolved-Solo.bat, or from PowerShell:
    .\Start-CDSolo.ps1                     # menu
    .\Start-CDSolo.ps1 -Map KF-BioticsLab -Difficulty 3 -Length 2
    .\Start-CDSolo.ps1 -Stats              # open the folder with the match files

  -Unpublished plays the packages you built or copied yourself. Someone who is
  also subscribed to the Workshop item gets that item's texts copied over the
  game's Localization folder at every start; with -Unpublished the texts of
  ..\Localization are put there and kept until the game closes.

  Difficulty: 0 Normal, 1 Hard, 2 Suicidal, 3 Hell on Earth
  Length:     0 Short (4 waves), 1 Medium (7), 2 Long (10)
#>
param(
    [string]$Map,
    [ValidateRange(0, 3)][int]$Difficulty = -1,
    [ValidateRange(0, 2)][int]$Length = -1,
    [switch]$Stats,
    [switch]$Unpublished,   # developers: load the packages from Unpublished
    [switch]$WhatIf,        # print the command line instead of starting the game
    [switch]$KeepTexts      # used by the script itself, see Start-KeepTexts
)

$ErrorActionPreference = 'Stop'
$ja = (Get-Culture).TwoLetterISOLanguageName -eq 'ja'
function T([string]$en, [string]$jp) { if ($ja) { $jp } else { $en } }

$DiffNames = if ($ja) { @('ノーマル', 'ハード', 'スーサイダル', 'ヘル・オン・アース') } else { @('Normal', 'Hard', 'Suicidal', 'Hell on Earth') }
$LenNames  = if ($ja) { @('ショート (4 ウェーブ)', 'ミディアム (7 ウェーブ)', 'ロング (10 ウェーブ)') } else { @('Short (4 waves)', 'Medium (7 waves)', 'Long (10 waves)') }
$StatsDir  = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame\Stats'
$SaveFile  = Join-Path $PSScriptRoot 'CDEvolved-Solo.json'
$PracticeMap = 'KF-CDTrainingCenter'   # the mod starts Free Practice on it by itself when played alone

# ---- the texts of a build of your own ----
$TextsFrom = Join-Path (Split-Path $PSScriptRoot) 'Localization'
$TextsTo   = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame\Localization'

# The hidden second copy of this script: puts the texts in place and keeps them open for reading, so that
# nothing can write over them. It ends, and lets go of them, when the game has closed or never came.
function Invoke-KeepTexts {
    $held = @()
    try {
        foreach ($f in Get-ChildItem $TextsFrom -Recurse -File) {
            $to = Join-Path $TextsTo $f.FullName.Substring($TextsFrom.Length + 1)
            New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
            if (Test-Path $to) { Set-ItemProperty $to IsReadOnly $false }
            Copy-Item $f.FullName $to -Force
            $held += [IO.File]::Open($to, 'Open', 'Read', 'Read')
        }
        $until = (Get-Date).AddMinutes(3)   # Steam may ask something first
        while (-not (Get-Process KFGame -ErrorAction SilentlyContinue) -and (Get-Date) -lt $until) { Start-Sleep 1 }
        while (Get-Process KFGame -ErrorAction SilentlyContinue) { Start-Sleep 2 }
    } finally {
        $held | ForEach-Object { $_.Close() }
    }
}

# Starts it and waits until the last file is held. The game starts either way.
function Start-KeepTexts {
    $last = Get-ChildItem $TextsFrom -Recurse -File -ErrorAction SilentlyContinue | Select-Object -Last 1
    if (-not $last) { return }
    $shell = (Get-Process -Id $PID).Path
    Start-Process $shell -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -KeepTexts"
    $to = Join-Path $TextsTo $last.FullName.Substring($TextsFrom.Length + 1)
    for ($i = 0; $i -lt 40; $i++) {
        Start-Sleep -Milliseconds 250
        if (-not (Test-Path $to)) { continue }
        try { [IO.File]::Open($to, 'Open', 'ReadWrite', 'ReadWrite').Close() } catch { return }
    }
    Write-Host (T 'The texts could not be kept in place; the game may show those of the Workshop version.' '文字のファイルを固定できませんでした。Workshop の版の文字が出ることがあります。') -ForegroundColor DarkYellow
}

if ($KeepTexts) { Invoke-KeepTexts; return }

# ---- find the game through Steam ----
function Find-KF2 {
    $steam = $null
    foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
        try {
            $p = Get-ItemProperty $key -ErrorAction Stop
            if ($p.SteamPath) { $steam = $p.SteamPath; break }
            if ($p.InstallPath) { $steam = $p.InstallPath; break }
        } catch { }
    }
    if (-not $steam) { return $null }
    $libs = @($steam)
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path $vdf) {
        foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) {
            $libs += ($m.Groups[1].Value -replace '\\\\', '\')
        }
    }
    foreach ($lib in $libs | Select-Object -Unique) {
        $exe = Join-Path $lib 'steamapps\common\killingfloor2\Binaries\Win64\KFGame.exe'
        if (Test-Path $exe) { return (Join-Path $lib 'steamapps\common\killingfloor2') }
    }
    return $null
}

function Get-Maps([string]$root) {
    $maps = @()
    if ($root) {
        $dir = Join-Path $root 'KFGame\BrewedPC\Maps'
        if (Test-Path $dir) {
            $maps = Get-ChildItem $dir -Recurse -Filter 'KF-*.kfm' | ForEach-Object { $_.BaseName }
        }
        # maps from the Workshop (subscribed custom maps) land in the cache
        $cache = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame\Cache'
        if (Test-Path $cache) {
            $maps += Get-ChildItem $cache -Recurse -Filter 'KF-*.kfm' -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName }
        }
        $dev = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame\Unpublished\BrewedPC'
        if ($Unpublished -and (Test-Path $dev)) {
            $maps += Get-ChildItem $dev -Recurse -Filter 'KF-*.kfm' -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName }
        }
    }
    $practice = $maps -contains $PracticeMap
    $maps = @($maps | Where-Object { $_ -ne $PracticeMap -and $_ -notmatch '(?i)^KF-(Default|MainMenu|Training|TutorialMap)' } | Sort-Object -Unique)
    if ($maps.Count -eq 0) { $maps = @('KF-BioticsLab', 'KF-BurningParis', 'KF-Outpost', 'KF-Prison', 'KF-VolterManor', 'KF-Farmhouse') }
    if ($practice) { $maps = @($PracticeMap) + $maps }   # first in the list
    return $maps
}

function Read-Choice([string]$prompt, [string[]]$items, [int]$default) {
    for ($i = 0; $i -lt $items.Count; $i++) {
        $mark = if ($i -eq $default) { '*' } else { ' ' }
        Write-Host ("  {0}{1,3}. {2}" -f $mark, ($i + 1), $items[$i])
    }
    while ($true) {
        $a = Read-Host ("{0} [{1}]" -f $prompt, ($default + 1))
        if ([string]::IsNullOrWhiteSpace($a)) { return $default }
        $n = 0
        if ([int]::TryParse($a, [ref]$n) -and $n -ge 1 -and $n -le $items.Count) { return $n - 1 }
        # a map name typed in part
        $hit = @(for ($i = 0; $i -lt $items.Count; $i++) { if ($items[$i] -like "*$a*") { $i } })
        if ($hit.Count -eq 1) { return $hit[0] }
        Write-Host (T 'Type a number from the list.' '一覧の番号を入力してください。')
    }
}

if ($Stats) {
    if (-not (Test-Path $StatsDir)) { New-Item -ItemType Directory -Force $StatsDir | Out-Null }
    Start-Process explorer.exe $StatsDir
    Write-Host (T "Match files: $StatsDir`nDrop them onto the stats page (page/stats.html) to see them." "試合の記録: $StatsDir`n戦績ページ（page/stats.html）にドロップすると見られます。")
    return
}

$root = Find-KF2
$last = $null
if (Test-Path $SaveFile) { try { $last = Get-Content $SaveFile -Raw | ConvertFrom-Json } catch { } }

$interactive = (-not $Map) -or $Difficulty -lt 0 -or $Length -lt 0
if ($interactive) {
    Write-Host ''
    Write-Host (T 'CD Evolved - solo play' 'CD Evolved - ソロで遊ぶ') -ForegroundColor Yellow
    if (-not $root) { Write-Host (T 'Killing Floor 2 was not found; Steam will be asked to start it.' 'Killing Floor 2 が見つからないので、Steam に起動を頼みます。') -ForegroundColor DarkYellow }
}

if (-not $Map) {
    $maps = Get-Maps $root
    $def = [Math]::Max(0, [array]::IndexOf($maps, $(if ($last) { $last.Map } else { 'KF-BioticsLab' })))
    Write-Host ''
    Write-Host (T 'Map:' 'マップ:')
    $names = @($maps | ForEach-Object { if ($_ -eq $PracticeMap) { T 'Practice area (loops, scores, no waves)' '練習場（くり返し練習とスコア。Wave なし）' } else { $_ } })
    $Map = $maps[(Read-Choice (T 'Number or part of the name' '番号か名前の一部') $names $def)]
}
if ($Map -notmatch '^KF-') { $Map = "KF-$Map" }
if ($Difficulty -lt 0) {
    Write-Host ''
    Write-Host (T 'Difficulty:' '難易度:')
    $Difficulty = Read-Choice (T 'Number' '番号') $DiffNames $(if ($last) { [int]$last.Difficulty } else { 3 })
}
# the length means nothing on the practice map: long, so every wave of the cycle can be practiced
if ($Length -lt 0 -and $Map -eq $PracticeMap) { $Length = 2 }
if ($Length -lt 0) {
    Write-Host ''
    Write-Host (T 'Length:' '長さ:')
    $Length = Read-Choice (T 'Number' '番号') $LenNames $(if ($last) { [int]$last.Length } else { 2 })
}

try { @{ Map = $Map; Difficulty = $Difficulty; Length = $Length } | ConvertTo-Json | Set-Content $SaveFile -Encoding UTF8 } catch { }

# braces: PowerShell would read "$Map?Game" as one variable name
$url = "${Map}?Game=CDEvolved.CD_Survival?Difficulty=${Difficulty}?GameLength=${Length}"
$extra = if ($Unpublished) { ' -useunpublished' } else { '' }
Write-Host ''
Write-Host ("{0} {1} / {2} / {3}" -f (T 'Starting' '起動します:'), $Map, $DiffNames[$Difficulty], $LenNames[$Length]) -ForegroundColor Green

if ($Unpublished -and -not $WhatIf) { Start-KeepTexts }

if ($root) {
    $exe = Join-Path $root 'Binaries\Win64\KFGame.exe'
    if ($WhatIf) { Write-Host "$exe $url$extra"; return }
    Start-Process -FilePath $exe -ArgumentList ($url + $extra) -WorkingDirectory (Split-Path $exe)
} else {
    # Steam drops everything after a bare '?', so it is sent as %3F (and spaces as %20)
    $link = 'steam://run/232090//' + (($url + $extra) -replace '\?', '%3F' -replace ' ', '%20') + '/'
    if ($WhatIf) { Write-Host $link; return }
    Start-Process $link
}
if ($Map -eq $PracticeMap) {
    Write-Host (T 'Press Ready in the lobby; the practice window then opens by itself (L key opens it again).' 'ロビーで準備完了を押すと、練習の画面が自動で開きます（もう一度開くときは L キー）。')
}
Write-Host (T 'In the game: !cdm opens the CD menu, !cdh the beginner''s guide.' 'ゲームの中では、!cdm で CD メニュー、!cdh で初心者ガイドが開きます。')
