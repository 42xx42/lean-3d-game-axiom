# Builds and runs the acceptance suite.
#
#   pwsh -File .\scripts\windows\test.ps1

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'env.ps1')

Push-Location $script:AxiomRoot
try {
    & lake build axiom_tests
    if ($LASTEXITCODE -ne 0) { throw 'lake build axiom_tests failed' }
    & (Join-Path $script:AxiomRoot '.lake\build\bin\axiom_tests.exe')
    if ($LASTEXITCODE -ne 0) { throw 'acceptance suite failed' }
} finally {
    Pop-Location
}
