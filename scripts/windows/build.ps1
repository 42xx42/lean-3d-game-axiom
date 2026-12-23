# Builds the game and the acceptance suite for Windows.
#
#   pwsh -File .\scripts\windows\build.ps1

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'env.ps1')

Push-Location $script:AxiomRoot
try {
    & lake build axiom axiom_tests
    if ($LASTEXITCODE -ne 0) { throw 'lake build failed' }
    Write-Host "[axiom] Built $script:AxiomRoot\.lake\build\bin\axiom.exe"
} finally {
    Pop-Location
}
