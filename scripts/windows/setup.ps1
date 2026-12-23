# Prepares the Windows build: fetches Lake dependencies, downloads the pinned
# raylib source and builds it as a static library with the same MinGW GCC
# toolchain that Lake uses for the Lean bindings.
#
#   pwsh -File .\scripts\windows\setup.ps1

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'env.ps1')

# Pinned by Raylib.lean @ 054884afbc8bc65e1df438db2b2ffdabcad427c8
$RaylibCommit = '2f63a15630d084290b0e41e13e8d9c35756152d4'

Push-Location $script:AxiomRoot
try {
    if (-not (Test-Path '.lake\packages\raylib\lakefile.lean')) {
        Write-Host '[axiom] Fetching Lake dependencies...'
        & lake update
        if ($LASTEXITCODE -ne 0) { throw 'lake update failed' }
    }

    $raylibDir = Join-Path $script:AxiomRoot '.lake\packages\raylib\raylib'
    $raylibBuild = Join-Path $raylibDir 'build'
    $raylibLib = Join-Path $raylibBuild 'raylib\libraylib.a'

    if (-not (Test-Path (Join-Path $raylibDir 'src\raylib.h'))) {
        Write-Host "[axiom] Fetching raylib $RaylibCommit..."
        New-Item -ItemType Directory -Force -Path $raylibDir | Out-Null

        $ok = $false
        $git = Get-Command git -ErrorAction SilentlyContinue
        if ($git) {
            & git -C (Join-Path $script:AxiomRoot '.lake\packages\raylib') submodule update --init --force raylib
            $ok = Test-Path (Join-Path $raylibDir 'src\raylib.h')
        }
        if (-not $ok) {
            # Fall back to the source tarball when the git submodule checkout
            # is unavailable (shallow clones, flaky networks, etc.).
            $archive = Join-Path $env:TEMP "raylib-$RaylibCommit.tar.gz"
            $url = "https://codeload.github.com/raysan5/raylib/tar.gz/$RaylibCommit"
            Write-Host "[axiom] Downloading $url"
            & "$env:SystemRoot\System32\curl.exe" -sSL --retry 4 --retry-all-errors -o $archive $url
            if ($LASTEXITCODE -ne 0) { throw 'Failed to download raylib source' }
            & "$env:SystemRoot\System32\tar.exe" -xzf $archive -C $raylibDir --strip-components=1
            if ($LASTEXITCODE -ne 0) { throw 'Failed to extract raylib source' }
            Remove-Item -Force $archive -ErrorAction SilentlyContinue
        }
        if (-not (Test-Path (Join-Path $raylibDir 'src\raylib.h'))) {
            throw 'raylib source is still missing after checkout'
        }
    }

    Write-Host '[axiom] Building raylib...'
    $cFlags = @()
    if ($env:AXIOM_WIN_CRT_FLAG) { $cFlags += $env:AXIOM_WIN_CRT_FLAG }

    & cmake --fresh -S $raylibDir -B $raylibBuild -G Ninja `
        "-DCMAKE_C_COMPILER=$env:LEAN_CC" `
        "-DCMAKE_C_FLAGS=$($cFlags -join ' ')" `
        -DCMAKE_BUILD_TYPE=Release `
        -DBUILD_EXAMPLES=OFF `
        -DCUSTOMIZE_BUILD=ON `
        -DWITH_PIC=ON `
        -DPLATFORM=Desktop `
        -DSUPPORT_WINMM_HIGHRES_TIMER=OFF
    if ($LASTEXITCODE -ne 0) { throw 'cmake configure failed for raylib' }

    & cmake --build $raylibBuild
    if ($LASTEXITCODE -ne 0) { throw 'cmake build failed for raylib' }

    if (-not (Test-Path $raylibLib)) { throw "raylib library was not produced at $raylibLib" }
    Write-Host "[axiom] raylib ready: $raylibLib"
} finally {
    Pop-Location
}
