<#
.SYNOPSIS
  Starts CD Evolved alone: solo practice, or a match with the map, difficulty and
  length you pick. The game opens straight into it. No console, no server.

.DESCRIPTION
  First checks what is needed: the game, Steam, and CD Evolved from the Steam
  Workshop. If CD Evolved is missing it opens its Workshop page, waits until Steam
  has downloaded it and goes on by itself.

  Finds Killing Floor 2 through Steam and starts KFGame.exe with
  KF-<map>?Game=CDEvolved.CD_Survival?Difficulty=<n>?GameLength=<n>.
  The last choice is kept in CDEvolved-Solo.json next to this script.
  If the game cannot be found, it falls back to a steam://run link (Steam then
  asks once whether to start the game with these options).

  Run it by double-clicking CDEvolved-Solo.bat, or from PowerShell:
    .\Start-CDSolo.ps1                     # menu (practice, match, desktop shortcuts)
    .\Start-CDSolo.ps1 -Practice           # straight into solo practice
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
    [switch]$Practice,      # the practice map, with the difficulty of the last time
    [switch]$Stats,
    [switch]$Unpublished,   # developers: load the packages from Unpublished
    [switch]$WhatIf,        # print the command line instead of starting the game, open nothing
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
$WorkshopId = '3862165189'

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
function Find-Steam {
    foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam') {
        try {
            $p = Get-ItemProperty $key -ErrorAction Stop
            if ($p.SteamPath) { return $p.SteamPath }
            if ($p.InstallPath) { return $p.InstallPath }
        } catch { }
    }
    return $null
}

function Find-KF2([string]$steam) {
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

# ---- CD Evolved from the Workshop ----
# Steam downloads the item next to the game's library; the game copies it into its Cache when it starts.
function Get-ItemDir([string]$root) {
    Join-Path (Split-Path (Split-Path $root)) "workshop\content\232090\$WorkshopId"
}

# 'ok', 'none' (not subscribed or not downloaded yet) or 'old' (downloaded, but without the practice map)
function Get-ItemState([string]$root, [bool]$needMap) {
    $dir = Get-ItemDir $root
    # Steam moves a finished download here in one go, so a file that is here is complete
    if (-not (Test-Path (Join-Path $dir 'BrewedPC\CDEvolved.u'))) { return 'none' }
    if ($needMap -and -not (Get-ChildItem $dir -Recurse -Filter "$PracticeMap.kfm" -ErrorAction SilentlyContinue)) { return 'old' }
    return 'ok'
}

# Opens the Workshop page and waits for the download. True when everything is there.
function Wait-Item([string]$root, [bool]$needMap) {
    $state = Get-ItemState $root $needMap
    if ($state -eq 'ok') { return $true }
    Write-Host ''
    if ($state -eq 'none') {
        Write-Host (T 'CD Evolved is not on this PC yet.' 'CD Evolved がまだこの PC に入っていません。') -ForegroundColor Yellow
        Write-Host (T 'Press Subscribe on the page that opens in Steam. This goes on by itself when the download is done.' 'Steam で開くページの「サブスクライブ」を押してください。ダウンロードが終わると、自動で先へ進みます。')
    } else {
        Write-Host (T 'The CD Evolved on this PC has no practice area yet: it is waiting for an update.' 'この PC の CD Evolved は古い版で、練習場がまだ入っていません。更新を待っています。') -ForegroundColor Yellow
        Write-Host (T 'Look at Downloads in Steam. If nothing is downloading, restart Steam. This goes on by itself when the update is done.' 'Steam の「ダウンロード」を見てください。何も始まらないときは Steam を再起動してください。更新が終わると、自動で先へ進みます。')
    }
    if ($WhatIf) { return $false }
    Start-Process "steam://url/CommunityFilePage/$WorkshopId"
    Write-Host (T 'Waiting (Ctrl+C to stop) ' '待っています（やめるときは Ctrl+C） ') -NoNewline
    $until = (Get-Date).AddMinutes(20)
    while ((Get-Date) -lt $until) {
        Start-Sleep 3
        if ((Get-ItemState $root $needMap) -eq 'ok') { Write-Host ' OK' -ForegroundColor Green; return $true }
        Write-Host '.' -NoNewline
    }
    Write-Host ''
    Write-Host (T 'It has not arrived. Check Downloads in Steam, then run this again.' 'まだ届きません。Steam の「ダウンロード」を確かめてから、もう一度実行してください。') -ForegroundColor Red
    return $false
}

# The game needs Steam running and signed in; without it the Workshop items are not loaded.
function Start-Steam([string]$steam) {
    $ready = {
        if (-not (Get-Process steam -ErrorAction SilentlyContinue)) { return $false }
        try { return (Get-ItemProperty 'HKCU:\Software\Valve\Steam\ActiveProcess' -ErrorAction Stop).ActiveUser -ne 0 } catch { return $true }
    }
    if (& $ready) { return $true }
    Write-Host (T 'Starting Steam. Sign in if it asks.' 'Steam を起動します。サインインを求められたら、サインインしてください。') -ForegroundColor DarkYellow
    if ($WhatIf) { return $true }
    Start-Process (Join-Path $steam 'steam.exe')
    for ($i = 0; $i -lt 90; $i++) { Start-Sleep 2; if (& $ready) { Start-Sleep 3; return $true } }
    Write-Host (T 'Steam is not ready. Sign in to Steam, then run this again.' 'Steam の準備ができていません。Steam にサインインしてから、もう一度実行してください。') -ForegroundColor Red
    return $false
}

# ---- desktop shortcuts ----
function New-Shortcuts([string]$root) {
    $bat = Join-Path $PSScriptRoot 'CDEvolved-Solo.bat'
    $desk = [Environment]::GetFolderPath('Desktop')
    $sh = New-Object -ComObject WScript.Shell
    foreach ($x in @(@((T 'CD Evolved Practice' 'CD Evolved 練習'), '-Practice'), @((T 'CD Evolved Solo' 'CD Evolved ソロ'), ''))) {
        $to = Join-Path $desk ($x[0] + '.lnk')
        if ($WhatIf) { Write-Host "$to -> $bat $($x[1])"; continue }
        $l = $sh.CreateShortcut($to)
        $l.TargetPath = $bat
        $l.Arguments = $x[1]
        $l.WorkingDirectory = $PSScriptRoot
        if ($root) { $l.IconLocation = (Join-Path $root 'Binaries\Win64\KFGame.exe') + ',0' }
        $l.Save()
        Write-Host (T "Made: $to" "作りました: $to") -ForegroundColor Green
    }
    Write-Host (T 'They point to this folder, so keep it where it is.' 'このフォルダを指しているので、フォルダは動かさないでください。')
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
        # and next to the game until it has started once
        $ws = Get-ItemDir $root
        if (Test-Path $ws) { $maps += Get-ChildItem $ws -Recurse -Filter 'KF-*.kfm' -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName } }
        $dev = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame\Unpublished\BrewedPC'
        if ($Unpublished -and (Test-Path $dev)) {
            $maps += Get-ChildItem $dev -Recurse -Filter 'KF-*.kfm' -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName }
        }
    }
    $maps = @($maps | Where-Object { $_ -ne $PracticeMap -and $_ -notmatch '(?i)^KF-(Default|MainMenu|Training|TutorialMap)' } | Sort-Object -Unique)
    if ($maps.Count -eq 0) { $maps = @('KF-BioticsLab', 'KF-BurningParis', 'KF-Outpost', 'KF-Prison', 'KF-VolterManor', 'KF-Farmhouse') }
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

$steamDir = Find-Steam
$root = Find-KF2 $steamDir
$last = $null
if (Test-Path $SaveFile) { try { $last = Get-Content $SaveFile -Raw | ConvertFrom-Json } catch { } }

$interactive = -not $Practice -and ((-not $Map) -or $Difficulty -lt 0 -or $Length -lt 0)
if ($interactive) {
    Write-Host ''
    Write-Host (T 'CD Evolved - solo play' 'CD Evolved - ソロで遊ぶ') -ForegroundColor Yellow
}

if (-not $root) {
    if (-not $steamDir) {
        Write-Host (T 'Steam was not found. Install Steam and Killing Floor 2, then run this again.' 'Steam が見つかりません。Steam と Killing Floor 2 を入れてから、もう一度実行してください。') -ForegroundColor Red
        exit 1
    }
    Write-Host (T 'Killing Floor 2 was not found; Steam will be asked to start it (or to install it).' 'Killing Floor 2 が見つからないので、Steam に起動（入っていなければインストール）を頼みます。') -ForegroundColor DarkYellow
}
if (Get-Process KFGame -ErrorAction SilentlyContinue) {
    Write-Host (T 'Killing Floor 2 is already running. Close it, then run this again.' 'Killing Floor 2 がもう動いています。閉じてから、もう一度実行してください。') -ForegroundColor Red
    if (-not $WhatIf) { exit 1 }
}

if ($interactive -and -not $Map) {
    while ($true) {
        Write-Host ''
        $what = Read-Choice (T 'Number' '番号') @(
            (T 'Practice alone (loops and scores, no waves)' 'ひとりで練習する（くり返しとスコア。Wave なし）'),
            (T 'Play a match alone' 'ひとりで試合をする'),
            (T 'Put shortcuts on the desktop' 'デスクトップにショートカットを作る')
        ) $(if ($last -and $last.Map -ne $PracticeMap) { 1 } else { 0 })
        if ($what -ne 2) { break }
        New-Shortcuts $root
    }
    if ($what -eq 0) { $Map = $PracticeMap }
}
if ($Practice) {
    $Map = $PracticeMap
    if ($Difficulty -lt 0) { $Difficulty = if ($last) { [int]$last.Difficulty } else { 3 } }
}

# everything in place? (a build of your own does not need the Workshop item)
if ($root -and -not $Unpublished) {
    if (-not (Start-Steam $steamDir)) { exit 1 }
    if (-not (Wait-Item $root ($Map -eq $PracticeMap)) -and -not $WhatIf) { exit 1 }
}

if (-not $Map) {
    $maps = @(Get-Maps $root)
    $def = [Math]::Max(0, [array]::IndexOf($maps, $(if ($last -and $last.Map -ne $PracticeMap) { $last.Map } else { 'KF-BioticsLab' })))
    Write-Host ''
    Write-Host (T 'Map:' 'マップ:')
    $Map = $maps[(Read-Choice (T 'Number or part of the name' '番号か名前の一部') $maps $def)]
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
