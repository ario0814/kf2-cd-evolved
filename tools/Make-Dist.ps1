<#
.SYNOPSIS
  Puts together the Steam Workshop upload of CD Evolved in dist\ (nothing is uploaded).

.DESCRIPTION
  1. Stops when a package folder holds a .uc, .uci or .upk that is changed, untracked or ignored by
     git: KFEditor compiles every .uc it finds there, so the build would hold code that is not in the
     published source. Checked again after -Build, which writes some of the .uc files itself.
     With -Build, runs Build-CD.ps1 -Full.
  2. Checks that the compiled packages are newer than every source file, and that no file was added
     to or taken out of a Classes folder since (a removed class stays in the old .u).
  3. Copies into dist\package (the Workshop item's content, the same layout as other script mods):
       BrewedPC\CDEvolvedUI.u, CDEvolvedCycles.u, CDEvolved.u, CDEvolvedContent.u, CombinedSound.upk
       Localization\<LANG>\CDEvolved.<ext>, CDEvolvedContent.<ext>
       LICENSE.txt, NOTICE.txt, SOURCE.txt (GPL-3.0: the notices, and the commit and URL of the
       source of this build)
       BrewedPC\Maps\*.kfm with -MapDir: the cooked maps of that folder. They are not in this
       repository and not under the GPL, so SOURCE.txt records the SHA-256 of each one and points
       to their terms in NOTICE.txt.
     CDEvolvedWeb.<ext> is left out: it is compiled into CD_WebDict.uc and not read at run time.
     dist\server\Web gets the files a server serves from KFGame\Web (the welcome screen pictures
     from config\web); they are not part of the Workshop item, New-CDServer.ps1 copies them.
     dist\server\new-cdserver.sh is the Linux setup script (it finds the pictures in Web next to it).
  4. Writes dist\workshop.txt for Binaries\WorkshopUserTool.exe, with the description from
     config\workshop\description.txt ({{VERSION}} and {{SOURCE_URL}} filled in) and the preview
     image config\workshop\preview.jpg.

  To upload (Steam must be running, signed in to an account that owns Killing Floor 2):
     Copy-Item dist\workshop.txt '<Documents>\My Games\KillingFloor2\cde-workshop.txt'
     & '<KF2Root>\Binaries\WorkshopUserTool.exe' cde-workshop.txt
  The tool only reads a file in My Games\KillingFloor2. A new item starts private.

  -DevOnly goes on with uncommitted code, for a test server of your own. That output cannot be
  uploaded by mistake: there is no workshop.txt, and dist\NOT-FOR-RELEASE.txt and SOURCE.txt say why.

  -OutDir puts everything in another folder and leaves dist\ alone. That folder is emptied first, so
  it must be new, empty or made by this script.

.EXAMPLE
  .\tools\Make-Dist.ps1 -Build
.EXAMPLE
  .\tools\Make-Dist.ps1 -Build -MapDir <folder with the cooked KF-CDTrainingCenter.kfm>
.EXAMPLE
  .\tools\Make-Dist.ps1 -Build -DevOnly
#>
[CmdletBinding()]
param(
    [string]$KF2Root = 'D:\SteamLibrary\steamapps\common\killingfloor2',
    [string]$UserGameDir = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'My Games\KillingFloor2\KFGame'),
    # Where the source code of this build is published (required by GPL-3.0 before uploading).
    # The repository must be public before the Workshop item is.
    [string]$SourceUrl = 'https://github.com/ario0814/kf2-cd-evolved',
    [string]$Title = 'CD Evolved',
    [string]$Tags = 'GameModes',
    # a folder with the cooked .kfm files to put in the item
    [string]$MapDir,
    # where to put everything instead of dist\
    [string]$OutDir,
    [switch]$Build,
    # go on although the package folders hold uncommitted code; the output is not for release
    [switch]$DevOnly
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path $PSScriptRoot -Parent
$Packages = @('CDEvolvedUI', 'CDEvolvedCycles', 'CDEvolved', 'CDEvolvedContent')
$Script = Join-Path $UserGameDir 'Unpublished\BrewedPC\Script'
$Dist = if ($OutDir) { $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutDir).TrimEnd('\', '/') } else { Join-Path $RepoRoot 'dist' }
$Package = Join-Path $Dist 'package'
$WorkshopDir = Join-Path $RepoRoot 'config\workshop'

# The files in the package folders that are not exactly what git has committed: changed, staged,
# untracked or ignored (.gitignore does not stop KFEditor from compiling a file)
function Get-UncommittedCode {
    $out = @(git -C $RepoRoot -c core.quotepath=false status --porcelain --no-renames --untracked-files=all --ignored=matching -- $Packages)
    if ($LASTEXITCODE) { throw 'git status failed: cannot tell whether the source is committed.' }
    @($out | Where-Object { $_ -match '\.(uc|uci|upk)"?$' })
}
function Assert-Committed([string]$When) {
    $found = @(Get-UncommittedCode)
    if (-not $found.Count) { return }
    $list = ($found | ForEach-Object { "  $_" }) -join "`n"
    if ($DevOnly) {
        Write-Warning "Uncommitted code in the package folders ($When); going on because of -DevOnly:`n$list"
        return
    }
    throw "Uncommitted code in the package folders ($When): it would be in the build but not in the published source.`n$list`nCommit it or move it out of the folder. For a test of your own, use -DevOnly."
}
# the output folder is emptied below: never one that holds something else
if ($OutDir -and (Test-Path $Dist)) {
    if (-not (Test-Path $Dist -PathType Container)) { throw "-OutDir $Dist is a file." }
    if (@(Get-ChildItem $Dist -Force).Count -and -not (Test-Path (Join-Path $Dist 'package\SOURCE.txt'))) {
        throw "-OutDir $Dist is not empty and was not made by this script. Give a new or empty folder."
    }
}
$maps = @()
if ($MapDir) {
    if (-not (Test-Path $MapDir -PathType Container)) { throw "-MapDir $MapDir is not a folder." }
    $maps = @(Get-ChildItem $MapDir -File -Filter *.kfm | Sort-Object Name)
    if (-not $maps.Count) { throw "-MapDir $MapDir has no .kfm file." }
}
# the Workshop text must not promise a map that is not in the item
foreach ($m in [regex]::Matches((Get-Content (Join-Path $WorkshopDir 'description.txt') -Raw -Encoding UTF8), '\bKF-CD\w+') | ForEach-Object Value | Sort-Object -Unique) {
    if ($maps.BaseName -contains $m) { continue }
    if (-not $DevOnly) { throw "description.txt names the map $m, but it is not in the package. Give its folder with -MapDir." }
    Write-Warning "description.txt names the map $m, but it is not in the package (-MapDir)."
}

Assert-Committed 'before the build'

if ($Build) {
    & (Join-Path $PSScriptRoot 'Build-CD.ps1') -Full -KF2Root $KF2Root -UserGameDir $UserGameDir
    if ($LASTEXITCODE) { throw 'Build failed.' }
    Assert-Committed 'after the build'
}

# --- version
$info = Get-Content (Join-Path $RepoRoot 'CDEvolved\CD_BuildInfo.uci') -Raw -Encoding Unicode
$Version = if ($info -match 'CD_VERSION\s+"([^"]+)"') { $Matches[1] } else { 'unknown' }

# --- the compiled packages must exist and be newer than the sources
$oldest = $null
foreach ($p in $Packages) {
    $u = Join-Path $Script "$p.u"
    if (-not (Test-Path $u)) { throw "$u is missing. Build first (-Build)." }
    $t = (Get-Item $u).LastWriteTime
    if (-not $oldest -or $t -lt $oldest) { $oldest = $t }
}
$newer = $Packages | ForEach-Object { Get-ChildItem (Join-Path $RepoRoot $_) -Recurse -File -Include *.uc, *.uci } |
    Where-Object { $_.LastWriteTime -gt $oldest }
# a file taken out (or added with an old date) changes no file's time, only its folder's
$newer = @($newer) + @($Packages | ForEach-Object { Get-Item (Join-Path $RepoRoot "$_\Classes") } | Where-Object { $_.LastWriteTime -gt $oldest })
if ($newer) {
    $newer | Select-Object -First 5 | ForEach-Object { Write-Warning "Newer than the build: $($_.FullName)" }
    throw 'Sources changed after the last build. Run with -Build.'
}
# from the repository: the SDK writes a cooked file with the same name into BrewedPC folders
$sound = Join-Path $RepoRoot 'CDEvolved\CombinedSound.upk'
if (-not (Test-Path $sound)) { throw "$sound is missing." }

# --- dist\package
if (Test-Path $Dist) { Remove-Item $Dist -Recurse -Force }
New-Item -ItemType Directory -Force (Join-Path $Package 'BrewedPC') | Out-Null
foreach ($p in $Packages) { Copy-Item (Join-Path $Script "$p.u") (Join-Path $Package 'BrewedPC') }
Copy-Item $sound (Join-Path $Package 'BrewedPC')
$mapLines = @()
if ($maps.Count) {
    $mapsTo = Join-Path $Package 'BrewedPC\Maps'
    New-Item -ItemType Directory -Force $mapsTo | Out-Null
    $mapLines = @('', 'Maps in this build, made outside this repository (SHA-256):')
    foreach ($m in $maps) {
        Copy-Item $m.FullName $mapsTo
        # of the copy, so the record is of what is uploaded
        $mapLines += "  $($m.Name)  $((Get-FileHash (Join-Path $mapsTo $m.Name) -Algorithm SHA256).Hash)"
    }
    $mapLines += 'The maps are separate works and are not under the GPL. NOTICE.txt has their terms.'
}

foreach ($dir in Get-ChildItem (Join-Path $RepoRoot 'Localization') -Directory) {
    $files = Get-ChildItem $dir.FullName -File | Where-Object { $_.BaseName -in @('CDEvolved', 'CDEvolvedContent') }
    if (-not $files) { continue }
    $to = Join-Path $Package "Localization\$($dir.Name)"
    New-Item -ItemType Directory -Force $to | Out-Null
    $files | ForEach-Object { Copy-Item $_.FullName $to }
}

Copy-Item (Join-Path $RepoRoot 'LICENSE') (Join-Path $Package 'LICENSE.txt')

# --- dist\server\Web: files for the server's KFGame\Web (not uploaded)
$webSrc = Join-Path $RepoRoot 'config\web'
if (Test-Path $webSrc) {
    $webTo = Join-Path $Dist 'server\Web'
    New-Item -ItemType Directory -Force $webTo | Out-Null
    Copy-Item (Join-Path $webSrc '*') $webTo -Recurse -Force
}
# the Linux setup script, next to Web (it finds the pictures there)
New-Item -ItemType Directory -Force (Join-Path $Dist 'server') | Out-Null
Copy-Item (Join-Path $RepoRoot 'tools\new-cdserver.sh') (Join-Path $Dist 'server\new-cdserver.sh')
# dist\server\Fleet: the page that watches several servers from the admin's own PC (#76)
$fleetTo = Join-Path $Dist 'server\Fleet'
New-Item -ItemType Directory -Force (Join-Path $fleetTo 'fleet') | Out-Null
Copy-Item (Join-Path $RepoRoot 'tools\Start-CDFleet.ps1') $fleetTo
foreach ($f in 'index.html', 'fleet.js', 'fleet.css') { Copy-Item (Join-Path $RepoRoot "tools\fleet\$f") (Join-Path $fleetTo "fleet\$f") }
# dist\solo: double-click launcher for a solo match (map, difficulty, length from a menu)
New-Item -ItemType Directory -Force (Join-Path $Dist 'solo') | Out-Null
foreach ($f in 'CDEvolved-Solo.bat', 'Start-CDSolo.ps1') { Copy-Item (Join-Path $RepoRoot "tools\$f") (Join-Path $Dist "solo\$f") }
Copy-Item (Join-Path $RepoRoot 'LICENSE') (Join-Path $Dist 'solo\LICENSE.txt')
# the same as a zip, for the GitHub release: the Workshop item cannot carry it to players
Compress-Archive -Path (Join-Path $Dist 'solo\*') -DestinationPath (Join-Path $Dist 'CDEvolved-Solo.zip') -Force
$sourceLine = if ($SourceUrl) { $SourceUrl } else { '(not published yet)' }
# GPL-3.0: the build must match published source, so name the commit it was built from
$commit = (git -C $RepoRoot rev-parse HEAD).Trim()
$dirty = @(git -C $RepoRoot status --porcelain --untracked-files=no)
$pushed = @(git -C $RepoRoot branch -r --contains $commit 2>$null)
$commitLine = "Commit of this build: $commit" + $(if ($SourceUrl) { " ($SourceUrl/tree/$commit)" } else { '' })
if ($dirty.Count) { $commitLine += ', with uncommitted changes' }
if ($DevOnly) { $commitLine += "`r`nDEVELOPMENT BUILD (-DevOnly): not for release, the published source may not match it." }
@(
    "CD Evolved $Version"
    ''
    'A Killing Floor 2 server mod derived from Controlled Difficulty - Combined Edition by asapi'
    '(https://github.com/Asapi1020/CD-Combined-Edition), which is based on the Blackout Edition'
    'by Treedestroyed, a branch of the original Controlled Difficulty by Blackout'
    '(https://github.com/notblackout/kf2-controlled-difficulty).'
    ''
    'Licensed under the GNU General Public License v3.0 (LICENSE.txt). NOTICE.txt has the'
    'copyright holders, what was changed and when, and the content by others.'
    "Source code: $sourceLine"
    $commitLine
    $mapLines
) | Set-Content (Join-Path $Package 'SOURCE.txt') -Encoding UTF8
Copy-Item (Join-Path $RepoRoot 'NOTICE.md') (Join-Path $Package 'NOTICE.txt')

# --- dist\workshop.txt
$desc = Get-Content (Join-Path $WorkshopDir 'description.txt') -Raw -Encoding UTF8
$desc = $desc.Replace('{{VERSION}}', $Version)
if ($SourceUrl) { $desc = $desc.Replace('{{SOURCE_URL}}', $SourceUrl) }
if ($desc.Contains('"')) { throw 'description.txt must not contain double quotes (the upload tool reads the text between quotes).' }
# Steam's limit is 8000 bytes, not characters
$descBytes = [Text.Encoding]::UTF8.GetByteCount($desc)
if ($descBytes -ge 8000) { throw "description.txt is $descBytes bytes; Steam takes less than 8000." }
$preview = Join-Path $WorkshopDir 'preview.jpg'
if (-not (Test-Path $preview)) { throw "$preview is missing." }
if ((Get-Item $preview).Length -gt 1MB) { throw 'preview.jpg must be smaller than 1 MB.' }
Copy-Item $preview $Dist

if ($DevOnly) {
    # no workshop.txt: the upload tool has nothing to read
    @(
        'NOT FOR RELEASE: made with Make-Dist.ps1 -DevOnly. Do not upload it or give it to others.'
        'Uncommitted code in it:'
        $(Get-UncommittedCode)
    ) | Set-Content (Join-Path $Dist 'NOT-FOR-RELEASE.txt') -Encoding UTF8
} else {
@(
    "`$Description `"$($desc.Trim())`""
    "`$Title `"$Title`""
    "`$PreviewFile `"$(Join-Path $Dist 'preview.jpg')`""
    "`$Tags `"$Tags`""
    "`$MicroTxItem `"false`""
    "`$PackageDirectory `"$Package`""
) | Set-Content (Join-Path $Dist 'workshop.txt') -Encoding UTF8
}

# --- summary
Write-Host ''
Write-Host "CD Evolved $Version, put together in $Dist"
Get-ChildItem $Package -Recurse -File | ForEach-Object {
    '  {0,-48} {1,10:N0}' -f $_.FullName.Substring($Package.Length + 1), $_.Length
} | Write-Host
$mapLines | Where-Object { $_ } | Write-Host
$total = (Get-ChildItem $Package -Recurse -File | Measure-Object Length -Sum).Sum
Write-Host ('  total {0:N1} MB (the Workshop limit is 180 MB)' -f ($total / 1MB))
if (-not $SourceUrl -or $desc.Contains('{{SOURCE_URL}}')) {
    Write-Warning 'No -SourceUrl: GPL-3.0 needs the source to be available. Publish it and run again with -SourceUrl before uploading.'
}
if ($dirty.Count) {
    Write-Warning "Uncommitted changes ($($dirty.Count) files): this package matches no published commit. Commit, push and run again before uploading."
} elseif (-not $pushed.Count) {
    Write-Warning "Commit $($commit.Substring(0, 7)) is not pushed: push it (and make the repository public) before uploading, so the source of this build can be found."
}
if ($DevOnly) {
    Write-Warning 'DEVELOPMENT BUILD (-DevOnly): not for release. There is no workshop.txt; run again without -DevOnly to upload.'
    return
}
Write-Host ''
Write-Host 'Upload (not done by this script):'
Write-Host "  Copy-Item '$(Join-Path $Dist 'workshop.txt')' '$(Join-Path (Split-Path $UserGameDir) 'cde-workshop.txt')'"
Write-Host "  & '$(Join-Path $KF2Root 'Binaries\WorkshopUserTool.exe')' 'cde-workshop.txt'"
