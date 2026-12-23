# Dot-source this file to configure the Windows build environment:
#
#   . .\scripts\windows\env.ps1
#
# It locates Lean (elan), a MinGW-w64 GCC toolchain (w64devkit or MSYS2
# UCRT64) and CMake/Ninja, then exports LEAN_CC / CC / AXIOM_WIN_CRT_FLAG for
# Lake and the setup script.

$ErrorActionPreference = 'Stop'

$script:AxiomRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

function Add-AxiomPath([string]$dir) {
    if ($dir -and (Test-Path -LiteralPath $dir)) {
        $parts = $env:PATH -split ';'
        if ($parts -notcontains $dir) { $env:PATH = "$dir;$env:PATH" }
    }
}

# --- Lean / elan -----------------------------------------------------------
if (-not (Get-Command lake -ErrorAction SilentlyContinue)) {
    Add-AxiomPath (Join-Path $env:USERPROFILE '.elan\bin')
}
if (-not (Get-Command lake -ErrorAction SilentlyContinue)) {
    throw "lake was not found. Install Lean 4 via elan (https://leanprover-community.github.io/install/windows.html) first."
}

# --- MinGW-w64 GCC for the native bindings --------------------------------
if (-not $env:LEAN_CC) {
    $gcc = Get-Command gcc -ErrorAction SilentlyContinue
    if ($gcc) {
        $env:LEAN_CC = $gcc.Source
    } else {
        $candidates = @(
            'C:\w64devkit\bin\gcc.exe',
            (Join-Path $env:LOCALAPPDATA 'w64devkit\bin\gcc.exe'),
            'C:\msys64\ucrt64\bin\gcc.exe'
        )
        foreach ($c in $candidates) {
            if (Test-Path -LiteralPath $c) { $env:LEAN_CC = $c; break }
        }
    }
}
if (-not $env:LEAN_CC) {
    throw "No C compiler found. Install w64devkit (https://github.com/skeeto/w64devkit/releases) and add its bin directory to PATH, or set LEAN_CC to a MinGW-w64 gcc.exe."
}
if (-not (Test-Path -LiteralPath $env:LEAN_CC)) {
    throw "LEAN_CC points to '$($env:LEAN_CC)', which does not exist."
}
$env:CC = $env:LEAN_CC

# Make the compiler's sibling tools (cmake, ninja, make from w64devkit)
# available on PATH.
$gccDir = Split-Path -Parent $env:LEAN_CC
Add-AxiomPath $gccDir

# --- CMake / Ninja ---------------------------------------------------------
if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) {
    $vsRoots = @(
        'C:\Program Files\Microsoft Visual Studio\2022\Community',
        'C:\Program Files\Microsoft Visual Studio\2022\BuildTools',
        'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools',
        'C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools'
    )
    foreach ($vs in $vsRoots) {
        $cmakeDir = Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin'
        if (Test-Path -LiteralPath (Join-Path $cmakeDir 'cmake.exe')) { Add-AxiomPath $cmakeDir }
        $ninjaDir = Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja'
        if (Test-Path -LiteralPath (Join-Path $ninjaDir 'ninja.exe')) { Add-AxiomPath $ninjaDir }
    }
}
if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) {
    throw "cmake was not found. w64devkit bundles cmake and ninja; make sure its bin directory is on PATH."
}

# --- CRT selection ---------------------------------------------------------
# Lean 4 for Windows and raylib target the UCRT. w64devkit's GCC defaults to
# MSVCRT but can switch with -mcrtdll=ucrt; MSYS2 UCRT64 already targets UCRT.
if (-not (Test-Path Env:AXIOM_WIN_CRT_FLAG)) {
    if ($env:LEAN_CC.ToLower().Contains('w64devkit')) {
        $env:AXIOM_WIN_CRT_FLAG = '-mcrtdll=ucrt'
    } else {
        $env:AXIOM_WIN_CRT_FLAG = ''
    }
}

Write-Host "[axiom] LEAN_CC = $env:LEAN_CC"
Write-Host "[axiom] AXIOM_WIN_CRT_FLAG = '$env:AXIOM_WIN_CRT_FLAG'"
