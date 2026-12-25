# Makes the zip for GitHub Releases: one exe that needs no .NET install.
# Leaves release\ alone. Without -Draft the sources must be committed, because
# the GPL asks for the source of exactly this build (SOURCE.txt names the commit).
param([switch]$Draft)
$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    $version = ([xml](Get-Content CDOverlay.csproj)).Project.PropertyGroup.Version
    $commit = git rev-parse HEAD
    # The command and cycle lists are built from page\ and cycles\.
    $changes = git status --porcelain -- . ../page ../cycles ../LICENSE ../NOTICE.md
    if ($changes -and !$Draft) { throw "Commit these first, or use -Draft:`n$($changes -join "`n")" }

    # The same name in every release: the READMEs link to releases/latest/download.
    $name = 'CDEvolved-Overlay' + $(if ($Draft) { '-draft' })
    $dist = Join-Path $PSScriptRoot 'dist'
    $build = Join-Path $dist 'build'
    $stage = Join-Path $dist $name
    foreach ($folder in $build, $stage) { if (Test-Path $folder) { Remove-Item $folder -Recurse -Force } }
    New-Item -ItemType Directory -Force $build, $stage, "$stage\licenses" | Out-Null

    $target = '-p:RuntimeIdentifier=win-x64', '-p:SelfContained=true'
    dotnet publish CDOverlay.csproj -c Release @target -p:NuGetAudit=false -p:PublishSingleFile=true `
        -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true -o $build
    if ($LASTEXITCODE) { throw 'Publish failed' }
    $files = @(Get-ChildItem $build)
    if ($files.Count -ne 1) { throw "Expected one exe, got: $($files.Name -join ', ')" }

    Copy-Item "$build\CDOverlay.exe", ..\LICENSE, ..\NOTICE.md $stage
    Copy-Item package-readme.txt "$stage\README.txt"
    # The exe contains the .NET and WPF runtimes, so their notices go with it.
    $packs = (dotnet msbuild CDOverlay.csproj @target -t:ResolveFrameworkReferences -getItem:ResolvedRuntimePack |
        Out-String | ConvertFrom-Json).Items.ResolvedRuntimePack
    if (!$packs) { throw 'No runtime packs found' }
    foreach ($pack in $packs | Where-Object FrameworkName -ne 'Microsoft.AspNetCore.App') {
        $notices = @(Get-ChildItem $pack.PackageDirectory -File | Where-Object Name -match '^(LICENSE|THIRD-PARTY-NOTICES)')
        if (!$notices) { throw "No license in $($pack.PackageDirectory)" }
        foreach ($file in $notices) { Copy-Item $file.FullName "$stage\licenses\$($pack.FrameworkName)-$($file.Name)" }
    }
    $state = if ($changes) { "`nDRAFT: built with uncommitted changes. Do not publish." }
    "CD Evolved Command Overlay $version`nSource: https://github.com/ario0814/kf2-cd-evolved/tree/$commit/Overlay$state" |
        Set-Content "$stage\SOURCE.txt" -Encoding utf8

    # Tests write their report and pictures beside the exe, so they run on the build copy.
    $test = Start-Process "$build\CDOverlay.exe" '--test' -Wait -PassThru -WindowStyle Hidden
    if ($test.ExitCode) { throw 'Self-test failed. See dist\build\test.txt' }

    $zip = "$stage.zip"
    if (Test-Path $zip) { Remove-Item $zip }
    Compress-Archive $stage $zip
    $hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
    "$hash  $name.zip" | Set-Content "$zip.sha256" -Encoding ascii
    "{0}  {1:N1} MB`nSHA-256 {2}" -f $zip, ((Get-Item $zip).Length / 1MB), $hash
} finally { Pop-Location }
