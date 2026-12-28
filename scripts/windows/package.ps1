# Builds a self-contained Windows distribution under dist\:
#
#   dist\Axiom-Windows-x64\Axiom.exe      (no DLLs needed beyond Windows itself)
#   dist\Axiom-Windows-x64\licenses\...
#   dist\Axiom-First-Light-v<version>-Windows-x64.zip (+ .sha256)
#
#   pwsh -File .\scripts\windows\package.ps1

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'env.ps1')

Push-Location $script:AxiomRoot
try {
    & lake build axiom
    if ($LASTEXITCODE -ne 0) { throw 'lake build failed' }

    $info = Get-Content -Raw (Join-Path $script:AxiomRoot 'packaging\Info.plist')
    if ($info -notmatch '<key>CFBundleShortVersionString</key>\s*<string>([^<]+)</string>') {
        throw 'Could not read CFBundleShortVersionString from packaging\Info.plist'
    }
    $version = $Matches[1]

    $dist = Join-Path $script:AxiomRoot 'dist'
    $app = Join-Path $dist 'Axiom-Windows-x64'
    $licenses = Join-Path $app 'licenses'
    New-Item -ItemType Directory -Force -Path $licenses | Out-Null

    Copy-Item -Force (Join-Path $script:AxiomRoot '.lake\build\bin\axiom.exe') (Join-Path $app 'Axiom.exe')
    Copy-Item -Recurse -Force (Join-Path $script:AxiomRoot 'assets') (Join-Path $app 'assets')
    Copy-Item -Force (Join-Path $script:AxiomRoot 'assets\OFL.txt') (Join-Path $licenses 'NotoSansSC-OFL.txt')
    Copy-Item -Force (Join-Path $script:AxiomRoot 'LICENSE') (Join-Path $app 'LICENSE-Axiom.txt')
    Copy-Item -Force (Join-Path $script:AxiomRoot 'docs\THIRD_PARTY_NOTICES.md') (Join-Path $app 'THIRD_PARTY_NOTICES.md')
    Copy-Item -Force (Join-Path $script:AxiomRoot '.lake\packages\raylib\LICENSE') (Join-Path $licenses 'Raylib.lean-BSD-3-Clause.txt')
    Copy-Item -Force (Join-Path $script:AxiomRoot '.lake\packages\raylib\raylib\LICENSE') (Join-Path $licenses 'raylib-Zlib.txt')
    Copy-Item -Force (Join-Path $script:AxiomRoot '.lake\packages\pod\LICENSE') (Join-Path $licenses 'lean-pod-BSD-3-Clause.txt')
    Copy-Item -Force (Join-Path $script:AxiomRoot '.lake\packages\LSpec\LICENSE') (Join-Path $licenses 'LSpec-MIT.txt')

    $leanRoot = (& lake env printenv LEAN_SYSROOT 2>$null | Select-Object -First 1)
    if (-not $leanRoot) {
        $leanExe = (Get-Command lean).Source
        $leanRoot = Split-Path -Parent (Split-Path -Parent $leanExe)
    }
    $leanLicense = Join-Path $leanRoot 'LICENSE'
    if (Test-Path -LiteralPath $leanLicense) {
        Copy-Item -Force $leanLicense (Join-Path $licenses 'Lean-4-Apache-2.0.txt')
    }

    $zip = Join-Path $dist "Axiom-First-Light-v$version-Windows-x64.zip"
    Remove-Item -Force $zip -ErrorAction SilentlyContinue
    Compress-Archive -Path $app -DestinationPath $zip -Force
    $hash = (Get-FileHash -Algorithm SHA256 $zip).Hash.ToLower()
    # Write LF line endings so `sha256sum -c` works in Git Bash / MSYS2 too.
    [IO.File]::WriteAllText("$zip.sha256", "$hash  $(Split-Path -Leaf $zip)`n")

    Write-Host "[axiom] Packaged $zip"
    Write-Host "[axiom] SHA256 $hash"
} finally {
    Pop-Location
}
