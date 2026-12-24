$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    dotnet publish CDOverlay.csproj -c Release --self-contained false -p:NuGetAudit=false -o release
    if ($LASTEXITCODE) { throw 'Publish failed' }
    $test = Start-Process -FilePath "$PSScriptRoot\release\CDOverlay.exe" -ArgumentList '--test' -Wait -PassThru -WindowStyle Hidden
    if ($test.ExitCode) { throw 'Self-test failed. See release\test.txt' }
    Get-Content .\release\test.txt
} finally { Pop-Location }

