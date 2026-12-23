# Launches Axiom. Extra arguments are forwarded to the game, e.g.:
#
#   pwsh -File .\scripts\windows\run.ps1 --qa-title

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'env.ps1')

Push-Location $script:AxiomRoot
try {
    & lake exe axiom @args
    if ($LASTEXITCODE -ne 0) { throw "axiom exited with code $LASTEXITCODE" }
} finally {
    Pop-Location
}
