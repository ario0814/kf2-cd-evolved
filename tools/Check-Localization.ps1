<#
.SYNOPSIS
  Check the localization files against the English (INT) originals and the source code.

.DESCRIPTION
  For every package with an INT file under Localization\INT, compares each language file
  (Localization\<LANG>\<Package>.<lang>) with INT, and INT with the UnrealScript sources.

  Errors (exit code 1):
    Encoding        Non-ASCII text in a file without a UTF-16LE BOM. UE3 reads such files as ANSI, so the text is garbled.
    CodeRefMissing  A <local>Section.Key</local> tag or Localize("Section","Key","Pkg") call in code has no INT entry.
    Placeholder     The %s / %d style placeholders differ from INT.
    DuplicateKey    A key appears more than once in a section but is not a localized array in code.
    Syntax          A line that is not a section, key=value, comment or blank line, or an unterminated quote.

  Warnings:
    Missing         Key exists in INT but not in the language file (English is shown instead).
    Extra           Key exists in the language file but not in INT (obsolete or renamed key).
    Untranslated    Value is identical to INT.
    ArrayLength     A localized array has a different number of entries than INT.
    NoIntEntry      A localized variable is declared in code but has no INT entry (the default text in code is used).
    MissingFile     The language folder has no file for this package.

  Info:
    UnusedKey       INT key not referenced by a localized variable or a literal reference in code. Keys built at
                    run time cannot be detected, so check before removing.

  Review (ROADMAP #30, never an error): per language and package, how many translated texts a native
  speaker has reviewed (Localization\review-status.json, written by tools/loc-review.js import from the
  page/l10n.html review page). A text without a record is a draft; a record whose hash no longer matches
  the INT and translated text is stale and counts as draft. -Review lists the draft texts.

.EXAMPLE
  .\tools\Check-Localization.ps1
.EXAMPLE
  .\tools\Check-Localization.ps1 -Language JPN,CHN -Detail
.EXAMPLE
  .\tools\Check-Localization.ps1 -JsonPath localization-report.json -FailOnMissing
.EXAMPLE
  .\tools\Check-Localization.ps1 -Language KOR -Review
#>
[CmdletBinding()]
param(
    [string]$Root = (Split-Path $PSScriptRoot -Parent),
    # Limit the check to these language folders (e.g. JPN, CHN). Default: every folder except INT.
    [string[]]$Language,
    # Print every warning and info line, not only the errors and the summary.
    [switch]$Detail,
    # Treat Missing and Untranslated as errors (for languages that must be complete).
    [switch]$FailOnMissing,
    # Also write the full result as JSON.
    [string]$JsonPath,
    # List the texts of -Language that are not reviewed yet (draft or stale).
    [switch]$Review
)

$ErrorActionPreference = 'Stop'
$LocRoot = Join-Path $Root 'Localization'
$issues = New-Object System.Collections.Generic.List[object]

function Add-Issue([string]$Severity, [string]$Code, [string]$Lang, [string]$Package, [string]$Section, [string]$Key, [string]$Message) {
    $issues.Add([pscustomobject]@{
        Severity = $Severity; Code = $Code; Language = $Lang; Package = $Package
        Section = $Section; Key = $Key; Message = $Message
    })
}

# --- File reading ------------------------------------------------------------
function Read-LocFile([string]$Path) {
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $encoding = 'ASCII'
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
        $encoding = 'UTF-16LE'
        $text = [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
    } elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
        $encoding = 'UTF-16BE'
        $text = [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2)
    } elseif ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        $encoding = 'UTF-8 BOM'
        $text = [System.Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
    } else {
        $text = [System.Text.Encoding]::UTF8.GetString($bytes)
        foreach ($b in $bytes) { if ($b -ge 0x80) { $encoding = 'UTF-8 (no BOM)'; break } }
    }
    [pscustomobject]@{ Encoding = $encoding; Text = $text }
}

# Parses a UE3 .int file. Returns ordered map: "section|key" (lowercase) -> entry with values list.
function Parse-LocFile([string]$Path, [string]$Lang, [string]$Package) {
    $file = Read-LocFile $Path
    $entries = [ordered]@{}
    $seenSections = @{}
    $section = ''
    $lineNo = 0
    foreach ($raw in ($file.Text -split "`r?`n")) {
        $lineNo++
        $line = $raw.Trim()
        if ($line -eq '' -or $line.StartsWith(';')) { continue }
        if ($line -match '^\[(.+)\]$') {
            $section = $Matches[1].Trim()
            $sk = $section.ToLowerInvariant()
            if ($seenSections.ContainsKey($sk)) {
                Add-Issue 'Error' 'DuplicateSection' $Lang $Package $section '' "line ${lineNo}: [$section] already started at line $($seenSections[$sk]); UE3 uses the first value of a repeated key"
            } else { $seenSections[$sk] = $lineNo }
            continue
        }
        if ($line -notmatch '^([^=\s]+)\s*=(.*)$') {
            Add-Issue 'Error' 'Syntax' $Lang $Package $section '' "line ${lineNo}: not key=value: $line"
            continue
        }
        $key = $Matches[1]; $value = $Matches[2].Trim()
        if ($value.StartsWith('"')) {
            if ($value.Length -lt 2 -or -not $value.EndsWith('"')) {
                Add-Issue 'Error' 'Syntax' $Lang $Package $section $key "line ${lineNo}: unterminated quote"
            } else { $value = $value.Substring(1, $value.Length - 2) }
        }
        $arrayIndexed = $false
        $arrayIndex = -1
        if ($key -match '^(.+)\[(\d+)\]$') { $key = $Matches[1]; $arrayIndexed = $true; $arrayIndex = [int]$Matches[2] }
        $id = ($section + '|' + $key).ToLowerInvariant()
        if (-not $entries.Contains($id)) {
            $entries[$id] = [pscustomobject]@{ Section = $section; Key = $key; Values = [System.Collections.Generic.List[string]]::new(); Indexed = $arrayIndexed; Indices = [System.Collections.Generic.List[int]]::new() }
        }
        $entries[$id].Values.Add($value)
        $entries[$id].Indices.Add($arrayIndex)
    }
    $dupSections = @{}
    foreach ($i in $issues) { if ($i.Code -eq 'DuplicateSection' -and $i.Language -eq $Lang -and $i.Package -eq $Package) { $dupSections[$i.Section.ToLowerInvariant()] = $true } }
    [pscustomobject]@{ Encoding = $file.Encoding; Entries = $entries; HasNonAscii = ($file.Text -match '[^\x00-\x7F]'); DuplicatedSections = $dupSections }
}

# --- Code scanning -----------------------------------------------------------
$modifiers = 'var', 'localized', 'const', 'config', 'globalconfig', 'transient', 'private', 'protected', 'public',
    'protectedwrite', 'privatewrite', 'editconst', 'editinline', 'duplicatetransient', 'repnotify', 'noexport', 'native'
# Localized variables declared by engine classes (KFWeapon etc.) that repo classes inherit.
$EngineLocalizedKeys = 'ItemName', 'ItemDescription'
$declaredVars = @{}    # "class|key" -> @{ Package; IsArray; Section; Key } (declaring class only)
$codeRefs = @{}        # "section|key" -> @{ Package; Where }
$dynamicSections = @{} # sections read with a run-time key: Localize("Section", SomeVar, ...)
$parentOf = @{}        # class (lowercase) -> parent class (lowercase)
$classPackage = @{}    # class (lowercase) -> package
foreach ($pkgDir in Get-ChildItem $Root -Directory) {
    $classes = Join-Path $pkgDir.FullName 'Classes'
    if (-not (Test-Path $classes)) { continue }
    foreach ($uc in Get-ChildItem $classes -Filter *.uc -File) {
        $text = [System.IO.File]::ReadAllText($uc.FullName)
        $text = [regex]::Replace($text, '//[^\r\n]*', '')
        $text = [regex]::Replace($text, '(?s)/\*.*?\*/', '')
        $class = $uc.BaseName
        $classPackage[$class.ToLowerInvariant()] = $pkgDir.Name
        if ($text -match '(?m)^\s*class\s+\w+\s+extends\s+(\w+)') { $parentOf[$class.ToLowerInvariant()] = $Matches[1].ToLowerInvariant() }
        foreach ($m in [regex]::Matches($text, 'Localize\(\s*"([^"]+)"\s*,\s*[^"\s]')) { $dynamicSections[$m.Groups[1].Value.ToLowerInvariant()] = $true }
        foreach ($m in [regex]::Matches($text, '(?m)^\s*var\b[^;]*\blocalized\b[^;]*;')) {
            $stmt = $m.Value.TrimEnd(';') -replace 'var\s*\([^)]*\)', 'var'
            $isArray = $stmt -match 'array\s*<'
            $stmt = $stmt -replace 'array\s*<[^>]*>', 'array'
            $tokens = @($stmt -split '[\s,]+' | Where-Object { $_ -ne '' -and $modifiers -notcontains $_.ToLowerInvariant() })
            # first remaining token is the type, the rest are variable names
            foreach ($name in ($tokens | Select-Object -Skip 1)) {
                $static = $name -match '\[\s*\d+\s*\]'
                $name = $name -replace '\[.*$', ''
                $declaredVars[($class + '|' + $name).ToLowerInvariant()] = @{ Package = $pkgDir.Name; IsArray = ($isArray -or $static); Section = $class; Key = $name }
            }
        }
        foreach ($m in [regex]::Matches($text, '<local>([A-Za-z0-9_]+)\.([A-Za-z0-9_]+)</local>')) {
            # <local> tags are resolved with Localize(Section, Key, "CDEvolved") in CD_PlayerController.
            $codeRefs[($m.Groups[1].Value + '|' + $m.Groups[2].Value).ToLowerInvariant()] = @{ Package = 'CDEvolved'; Where = $uc.Name; Section = $m.Groups[1].Value; Key = $m.Groups[2].Value }
        }
        foreach ($m in [regex]::Matches($text, 'Localize\(\s*"([^"]+)"\s*,\s*"([^"]+)"\s*,\s*"([^"]+)"\s*\)')) {
            $codeRefs[($m.Groups[1].Value + '|' + $m.Groups[2].Value).ToLowerInvariant()] = @{ Package = $m.Groups[3].Value; Where = $uc.Name; Section = $m.Groups[1].Value; Key = $m.Groups[2].Value }
        }
    }
}

# Effective localized variables: every repo class sees the variables of its repo ancestors,
# and the localization section is the concrete class name.
$localizedVars = @{}
# the declared variables of each class, in the order of $declaredVars (looked up per class and ancestor below)
$declaredByClass = [System.Collections.Generic.Dictionary[string, System.Collections.Generic.List[string]]]::new([StringComparer]::Ordinal)
foreach ($id in $declaredVars.Keys) {
    $owner = $id.Substring(0, $id.IndexOf('|'))
    if (-not $declaredByClass.ContainsKey($owner)) { $declaredByClass[$owner] = [System.Collections.Generic.List[string]]::new() }
    $declaredByClass[$owner].Add($id)
}
$noVars = [System.Collections.Generic.List[string]]::new()
foreach ($cls in $classPackage.Keys) {
    $c = $cls; $guard = 0
    while ($c -and $guard -lt 50) {
        $ownIds = $noVars
        if ($declaredByClass.ContainsKey($c)) { $ownIds = $declaredByClass[$c] }
        foreach ($id in $ownIds) {
            $v = $declaredVars[$id]
            $eid = $cls + '|' + $v.Key.ToLowerInvariant()
            if (-not $localizedVars.ContainsKey($eid)) {
                $localizedVars[$eid] = @{ Package = $classPackage[$cls]; IsArray = $v.IsArray; Section = $cls; Key = $v.Key; DeclaredIn = $v.Section }
            }
        }
        $c = $parentOf[$c]; $guard++
    }
}

function Test-KeyUsed([string]$id, [string]$section, [string]$key) {
    if ($localizedVars.ContainsKey($id) -or $codeRefs.ContainsKey($id)) { return $true }
    $sec = $section.ToLowerInvariant()
    if ($dynamicSections.ContainsKey($sec)) { return $true }
    if ($classPackage.ContainsKey($sec) -and $EngineLocalizedKeys -contains $key) { return $true }
    return $false
}

# Keys allowed to stay identical to INT (proper nouns, abbreviations).
# Format per line: [LANG:]Section.Key   wildcards allowed, e.g. CustomMapName.*   ';' starts a comment.
$okUntranslated = @()
$okFile = Join-Path $LocRoot 'untranslated-ok.txt'
if (Test-Path $okFile) {
    $okUntranslated = @(Get-Content $okFile -Encoding UTF8 | ForEach-Object { ($_ -replace ';.*$', '').Trim() } | Where-Object { $_ })
}
function Test-UntranslatedOk([string]$lang, [string]$section, [string]$key) {
    foreach ($p in $okUntranslated) {
        $pl = $p; $plang = $null
        if ($p -match '^([A-Za-z]{3}):(.+)$') { $plang = $Matches[1]; $pl = $Matches[2] }
        if ($plang -and $plang -ine $lang) { continue }
        if ("$section.$key" -like $pl) { return $true }
    }
    return $false
}

function Get-Placeholders([string]$s) {
    if ($s.IndexOf('%') -lt 0) { return '' }
    (@([regex]::Matches($s, '%[0-9]*[a-zA-Z]') | ForEach-Object { $_.Value }) | Sort-Object) -join ' '
}

# --- Review state --------------------------------------------------------------
# Localization\review-status.json lists only the reviewed texts: languages.<LANG>.<Package>."Section.Key" (or
# "Section.Key[n]" for an array entry) = { state = 'reviewed'; hash }. hash is FNV-1a (32 bit, 8 hex digits) over
# the UTF-16 code units of INT text + U+0001 + translated text at review time, the same as page/l10n/model.js.
# No record = draft; a record whose hash no longer matches = stale (counts as draft). Never an error.
function Get-ReviewHash([string]$IntText, [string]$Text) {
    $s = $IntText + [char]1 + $Text
    [uint64]$h = 2166136261
    foreach ($c in $s.ToCharArray()) { $h = (($h -bxor [uint64][int]$c) * [uint64]16777619) % [uint64]4294967296 }
    '{0:x8}' -f $h
}
$reviewRecords = @{}   # "lang|package|id" -> hash (hashtable keys are case-insensitive)
$reviewFile = Join-Path $LocRoot 'review-status.json'
if (Test-Path $reviewFile) {
    try {
        $statusJson = [System.IO.File]::ReadAllText($reviewFile) | ConvertFrom-Json
        if ($statusJson.languages) {
            foreach ($lp in $statusJson.languages.PSObject.Properties) {
                foreach ($pp in $lp.Value.PSObject.Properties) {
                    foreach ($kp in $pp.Value.PSObject.Properties) {
                        if ($kp.Value.state -eq 'reviewed' -and $kp.Value.hash) {
                            $reviewRecords["$($lp.Name)|$($pp.Name)|$($kp.Name)"] = [string]$kp.Value.hash
                        }
                    }
                }
            }
        }
    } catch {
        Write-Host "review-status.json could not be read ($($_.Exception.Message)); every text counts as draft." -ForegroundColor Yellow
    }
}
$reviewSummary = New-Object System.Collections.Generic.List[object]
$reviewDraft = New-Object System.Collections.Generic.List[object]

# Counts the reviewed / draft / stale texts of one language file against INT (see above).
function Add-ReviewSummary([string]$Lang, [string]$Package, $Int, $Loc) {
    $texts = 0; $reviewed = 0; $draft = 0; $stale = 0
    if ($Loc) {
        foreach ($id in $Int.Entries.Keys) {
            if (-not $Loc.Entries.Contains($id)) { continue }
            $e = $Int.Entries[$id]; $l = $Loc.Entries[$id]
            $indexed = $false
            foreach ($ix in $e.Indices) { if ($ix -ge 0) { $indexed = $true; break } }
            $isArray = $indexed -or $e.Values.Count -gt 1
            for ($i = 0; $i -lt $e.Values.Count; $i++) {
                $n = $i; $j = $i
                if ($indexed) {
                    if ($e.Indices[$i] -ge 0) { $n = $e.Indices[$i] }
                    $j = $l.Indices.IndexOf($n)
                }
                if ($j -lt 0 -or $j -ge $l.Values.Count) { continue }
                $unit = if ($isArray) { "$($e.Section).$($e.Key)[$n]" } else { "$($e.Section).$($e.Key)" }
                $texts++
                $state = 'draft'
                $rec = $reviewRecords["$Lang|$Package|$unit"]
                if ($rec) { $state = if ($rec -eq (Get-ReviewHash $e.Values[$i] $l.Values[$j])) { 'reviewed' } else { 'stale' } }
                if ($state -eq 'reviewed') { $reviewed++; continue }
                $draft++
                if ($state -eq 'stale') { $stale++ }
                if ($Review) { $reviewDraft.Add([pscustomobject]@{ Language = $Lang; Package = $Package; Id = $unit; State = $state; Text = $l.Values[$j] }) }
            }
        }
    }
    $done = if ($texts -gt 0) { '{0:0.0}%' -f (100.0 * $reviewed / $texts) } else { '-' }
    $reviewSummary.Add([pscustomobject]@{ Language = $Lang; Package = $Package; Texts = $texts; Reviewed = $reviewed; Draft = $draft; Stale = $stale; Done = $done })
}

# --- Main --------------------------------------------------------------------
$intDir = Join-Path $LocRoot 'INT'
$intFiles = @(Get-ChildItem $intDir -File | Where-Object { $_.Extension -ieq '.int' })
$langDirs = @(Get-ChildItem $LocRoot -Directory | Where-Object { $_.Name -ne 'INT' })
if ($Language) { $langDirs = @($langDirs | Where-Object { $Language -contains $_.Name }) }
$summary = New-Object System.Collections.Generic.List[object]
$intPackages = @{}

foreach ($intFile in $intFiles) {
    $pkg = $intFile.BaseName
    $intPackages[$pkg.ToLowerInvariant()] = $true
    $int = Parse-LocFile $intFile.FullName 'INT' $pkg
    if ($int.HasNonAscii -and $int.Encoding -ne 'UTF-16LE') {
        Add-Issue 'Error' 'Encoding' 'INT' $pkg '' '' "non-ASCII text in a $($int.Encoding) file; save as UTF-16LE with BOM"
    }

    # INT vs code
    foreach ($id in $int.Entries.Keys) {
        $e = $int.Entries[$id]
        $isArray = $localizedVars.ContainsKey($id) -and $localizedVars[$id].IsArray
        if ($e.Values.Count -gt 1 -and -not $isArray -and -not $e.Indexed) {
            Add-Issue 'Error' 'DuplicateKey' 'INT' $pkg $e.Section $e.Key "$($e.Values.Count) entries, but not a localized array in code"
        }
        if (-not (Test-KeyUsed $id $e.Section $e.Key)) {
            Add-Issue 'Info' 'UnusedKey' 'INT' $pkg $e.Section $e.Key 'no localized variable or literal reference in code'
        }
    }
    foreach ($id in $codeRefs.Keys) {
        $r = $codeRefs[$id]
        if ($r.Package -ieq $pkg -and -not $int.Entries.Contains($id)) {
            Add-Issue 'Error' 'CodeRefMissing' 'INT' $pkg $r.Section $r.Key "referenced in $($r.Where)"
        }
    }
    foreach ($id in $declaredVars.Keys) {
        $v = $declaredVars[$id]
        if ($v.Package -ine $pkg) { continue }
        # Satisfied if the declaring class or any subclass has an INT entry for it.
        $found = $false
        foreach ($eid in $localizedVars.Keys) {
            $ev = $localizedVars[$eid]
            if ($ev.DeclaredIn -ieq $v.Section -and $ev.Key -ieq $v.Key -and $int.Entries.Contains($eid)) { $found = $true; break }
        }
        if (-not $found) {
            Add-Issue 'Warning' 'NoIntEntry' 'INT' $pkg $v.Section $v.Key 'declared localized in code; default text in code is used'
        }
    }

    # Each language vs INT
    foreach ($langDir in $langDirs) {
        $lang = $langDir.Name
        $file = Get-ChildItem $langDir.FullName -File | Where-Object { $_.BaseName -ieq $pkg } | Select-Object -First 1
        if (-not $file) {
            Add-Issue 'Warning' 'MissingFile' $lang $pkg '' '' "no $pkg.$($lang.ToLowerInvariant()) in $lang"
            $summary.Add([pscustomobject]@{ Language = $lang; Package = $pkg; Encoding = '-'; Keys = 0; Missing = $int.Entries.Count; Extra = 0; Untranslated = 0; Errors = 0; Coverage = '0%' })
            Add-ReviewSummary $lang $pkg $int $null
            continue
        }
        $before = $issues.Count
        $loc = Parse-LocFile $file.FullName $lang $pkg
        if ($loc.HasNonAscii -and $loc.Encoding -ne 'UTF-16LE') {
            Add-Issue 'Error' 'Encoding' $lang $pkg '' '' "$($file.Name): non-ASCII text in a $($loc.Encoding) file; UE3 will garble it. Save as UTF-16LE with BOM"
        }
        $missing = 0; $extra = 0; $untranslated = 0
        $missingSeverity = 'Warning'
        if ($FailOnMissing) { $missingSeverity = 'Error' }
        foreach ($id in $int.Entries.Keys) {
            $e = $int.Entries[$id]
            if (-not $loc.Entries.Contains($id)) {
                $missing++
                Add-Issue $missingSeverity 'Missing' $lang $pkg $e.Section $e.Key "INT: $($e.Values[0])"
                continue
            }
            $l = $loc.Entries[$id]
            # A repeated section is reported once as DuplicateSection; compare only its first value.
            $inDupSection = $loc.DuplicatedSections.ContainsKey($l.Section.ToLowerInvariant())
            if ($e.Values.Count -ne $l.Values.Count -and -not $inDupSection) {
                Add-Issue 'Warning' 'ArrayLength' $lang $pkg $e.Section $e.Key "INT has $($e.Values.Count) entries, $lang has $($l.Values.Count)"
            }
            $n = [Math]::Min($e.Values.Count, $l.Values.Count)
            if ($inDupSection) { $n = [Math]::Min($n, 1) }
            for ($i = 0; $i -lt $n; $i++) {
                $iv = $e.Values[$i]; $lv = $l.Values[$i]
                if ((Get-Placeholders $iv) -ne (Get-Placeholders $lv)) {
                    Add-Issue 'Error' 'Placeholder' $lang $pkg $e.Section $e.Key "INT [$(Get-Placeholders $iv)] vs $lang [$(Get-Placeholders $lv)]"
                }
                if ($iv -ceq $lv -and $iv -match '[A-Za-z]{2,}' -and -not (Test-UntranslatedOk $lang $e.Section $e.Key)) {
                    $untranslated++
                    Add-Issue $missingSeverity 'Untranslated' $lang $pkg $e.Section $e.Key "same as INT: $iv"
                }
            }
            if ($l.Values.Count -gt 1 -and $e.Values.Count -le 1 -and -not $l.Indexed -and -not $inDupSection) {
                Add-Issue 'Error' 'DuplicateKey' $lang $pkg $l.Section $l.Key "$($l.Values.Count) entries, INT has one"
            }
        }
        foreach ($id in $loc.Entries.Keys) {
            if (-not $int.Entries.Contains($id)) {
                $extra++
                $l = $loc.Entries[$id]
                Add-Issue 'Warning' 'Extra' $lang $pkg $l.Section $l.Key 'not in INT (obsolete or renamed?)'
            }
        }
        $errCount = @($issues | Select-Object -Skip $before | Where-Object { $_.Severity -eq 'Error' }).Count
        $total = $int.Entries.Count
        $coverage = if ($total -gt 0) { '{0:0.0}%' -f (100.0 * ($total - $missing - $untranslated) / $total) } else { '-' }
        $summary.Add([pscustomobject]@{
            Language = $lang; Package = $pkg; Encoding = $loc.Encoding; Keys = $loc.Entries.Count
            Missing = $missing; Extra = $extra; Untranslated = $untranslated; Errors = $errCount; Coverage = $coverage
        })
        Add-ReviewSummary $lang $pkg $int $loc
    }
}

# Packages that declare localized variables but ship no INT file at all.
$noFile = $declaredVars.Values | Where-Object { -not $intPackages.ContainsKey($_.Package.ToLowerInvariant()) } | Group-Object { $_.Package }
foreach ($g in $noFile) {
    Add-Issue 'Warning' 'NoIntEntry' 'INT' $g.Name '' '' "$($g.Count) localized variables but no Localization\INT\$($g.Name).int"
}

# --- Output ------------------------------------------------------------------
Write-Host ''
Write-Host "Localization check: $LocRoot" -ForegroundColor Cyan
$intSummary = $intFiles | ForEach-Object {
    $p = $_.BaseName
    [pscustomobject]@{
        Package = $p
        CodeRefMissing = @($issues | Where-Object { $_.Package -eq $p -and $_.Code -eq 'CodeRefMissing' }).Count
        NoIntEntry = @($issues | Where-Object { $_.Package -eq $p -and $_.Code -eq 'NoIntEntry' }).Count
        UnusedKey = @($issues | Where-Object { $_.Package -eq $p -and $_.Code -eq 'UnusedKey' }).Count
    }
}
Write-Host "`n[INT vs code]"
$intSummary | Format-Table -AutoSize | Out-String | Write-Host
Write-Host '[Languages vs INT]  Coverage = keys present and translated / INT keys'
$summary | Sort-Object Package, Language | Format-Table -AutoSize | Out-String | Write-Host
Write-Host '[Review]  Reviewed by a native speaker (page/l10n.html); Draft includes Stale (the English or the translation changed since the review)'
$reviewSummary | Sort-Object Package, Language | Format-Table -AutoSize | Out-String | Write-Host
if ($Review) {
    foreach ($grp in ($reviewDraft | Group-Object Language)) {
        Write-Host ("-- Not reviewed: {0} ({1})" -f $grp.Name, $grp.Count) -ForegroundColor Yellow
        foreach ($d in $grp.Group) {
            $text = if ($d.Text.Length -gt 90) { $d.Text.Substring(0, 87) + '...' } else { $d.Text }
            $mark = if ($d.State -eq 'stale') { ' (stale)' } else { '' }
            Write-Host "   $($d.Package) $($d.Id)$mark : $text"
        }
    }
    if ($reviewDraft.Count -eq 0) { Write-Host '-- Every translated text is reviewed.' -ForegroundColor Green }
}

$colors = @{ Error = 'Red'; Warning = 'Yellow'; Info = 'DarkGray' }
$shown = if ($Detail) { $issues } else { $issues | Where-Object { $_.Severity -eq 'Error' } }
foreach ($grp in ($shown | Group-Object Severity, Code)) {
    $first = $grp.Group[0]
    Write-Host ("-- {0} {1} ({2})" -f $first.Severity, $first.Code, $grp.Count) -ForegroundColor $colors[$first.Severity]
    foreach ($i in $grp.Group) {
        $where = (@($i.Language, $i.Package, $(if ($i.Section) { "[$($i.Section)]" }), $i.Key) | Where-Object { $_ }) -join ' '
        Write-Host "   $where : $($i.Message)"
    }
}

$errors = @($issues | Where-Object { $_.Severity -eq 'Error' }).Count
$warnings = @($issues | Where-Object { $_.Severity -eq 'Warning' }).Count
$infos = @($issues | Where-Object { $_.Severity -eq 'Info' }).Count
Write-Host ''
Write-Host ("Errors: {0}  Warnings: {1}  Info: {2}" -f $errors, $warnings, $infos) -ForegroundColor $(if ($errors) { 'Red' } elseif ($warnings) { 'Yellow' } else { 'Green' })
if (-not $Detail -and ($warnings + $infos) -gt 0) { Write-Host 'Run with -Detail to list warnings and info.' }

if ($JsonPath) {
    $report = [ordered]@{ Summary = $summary; Issues = $issues; Review = $reviewSummary }
    if ($Review) { $report.ReviewDraft = $reviewDraft }
    [pscustomobject]$report | ConvertTo-Json -Depth 5 | Set-Content -Path $JsonPath -Encoding UTF8
    Write-Host "JSON report: $JsonPath"
}
if ($errors -gt 0) { exit 1 }
exit 0
