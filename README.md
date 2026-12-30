# Axiom: First Light

**A first-person voxel game built in Lean 4.**

[![Lean 4](https://img.shields.io/badge/Lean-4.20-0d6b8f)](https://lean-lang.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Apple%20Silicon%20macOS-lightgrey)](#run-it)

You might know Lean as a language for proving mathematical theorems. Axiom uses
the same machinery to build a game.

The result is a small native voxel sandbox. Explore an island, walk or fly,
mine and place blocks, find its cave and marble sun gate, and return later to
the world you changed.

![Axiom: First Light title screen](screenshots/title.png)

![Exploring the voxel island](screenshots/gameplay.png)

## What makes it a Lean game?

The world generation, voxel storage, meshing, physics, ray casting, editing,
particles, procedural audio, saves, UI, and real-time game loop are written in
Lean 4.

[Raylib](https://www.raylib.com/) is the platform layer: it opens the window,
reads input, plays audio, and sends Lean's meshes to the GPU. In other words,
Lean owns the game; Raylib connects it to the computer.

This is a complete playable game, not a browser demo or a small Lean model
wrapped around an engine written in another language.

## What is in the world?

- A finite 96 × 96 × 48 island with beaches, forest, caves, ocean, clouds,
  stars, and a day/night cycle
- Walking, sprinting, jumping, and creative flight
- Mining and building with nine materials
- Block picking, debris, synthesized sound effects, and persistent saves
- A hidden cave and marble sun gate to discover
- Procedural 16 × 16 pixel-art block textures painted at start-up by Lean
  itself (no image files), voxel ambient occlusion, a layered day/night sky
  with sun, moon and stars, drifting clouds, shimmering ocean and ambient
  light motes

First Light is intentionally compact: there is no crafting, combat,
multiplayer, or infinite terrain.

## Play in the browser (WebAssembly)

This branch also builds Axiom as a WebAssembly app for desktop browsers:

**https://42xx42.github.io/lean-3d-game-axiom/**

- On first visit the page installs a small service worker so the browser enables
  cross-origin isolation (required by the Lean runtime's threads) and reloads
  itself once. After that, click **BEGIN** (or press Enter) to play.
- The build is ~86 MB of WebAssembly, so the first load takes a moment; it is
  cached afterwards. The game itself is all Lean: the only hand-written C left
  in the web link is a 4-function libuv link stub (`web/uv_stubs.c`).
- Saves live in the browser's `localStorage` (mirrored from the in-memory
  Emscripten filesystem), so a reload shows **CONTINUE**.
- The UI is bilingual: Simplified Chinese by default, press **L** on the title,
  pause or in-game screen to switch to English. The Chinese glyphs come from a
  46 KB subset of Noto Sans SC (`assets/ui-font.ttf`, OFL-1.1) that is embedded
  into the WebAssembly build and loaded with raylib's `LoadFontEx`. Running
  `python3 scripts/ui-font.py path/to/NotoSansSC[wght].ttf` regenerates the
  subset from the strings in `Axiom/*.lean` and `Main.lean` whenever UI text
  changes.
- Needs a browser with WebGL2, `SharedArrayBuffer` and WASM threads (current
  Chrome, Edge, Firefox, Safari). The web build pins Lean 4.15.0 and the
  Raylib.lean `web`-era revision, because Lean 4.20 has no `wasm32` runtime
  release.

To build it yourself (Linux or macOS, or CI):

```bash
# needs emsdk 3.1.44, cmake, ninja, python3, and the Lean 4.15.0 wasm32 runtime:
#   https://github.com/leanprover/lean4/releases/download/v4.15.0/lean-4.15.0-linux_wasm32.tar.zst
export LEAN_WASM_TOOLCHAIN=/path/to/lean-4.15.0-linux_wasm32
bash scripts/web/build.sh
# output: dist-web/ (serve over HTTP(S), e.g. `python3 -m http.server -d dist-web`)
```

The GitHub Actions workflow `.github/workflows/web.yml` runs this build and
deploys `dist-web/` to GitHub Pages on every push to the `web` branch.

## Run it

### Downloaded release

On an Apple Silicon Mac, unzip the release and open `Axiom.app`. Because the app
is ad-hoc signed rather than Apple-notarized, you may need to right-click it and
choose **Open** the first time.

### From source

You need Apple Silicon macOS 26, Homebrew
[`elan`](https://github.com/leanprover/elan), and `/usr/bin/clang`.

```bash
brew install elan
```

Clone this repository, enter its directory, then run:

```bash
./scripts/setup.sh
./scripts/build.sh
./scripts/run.sh
```

The first setup builds the pinned Raylib source, including Axiom's small macOS
Retina resize fix, and can take several minutes.
Afterwards, `./scripts/run.sh` launches the game.

### From source (Windows)

You need Windows 10/11 x64, [Lean 4 via `elan`](https://leanprover-community.github.io/install/windows.html),
and a MinGW-w64 GCC toolchain. The scripts look for `gcc` on `PATH` (or
`LEAN_CC`); [w64devkit](https://github.com/skeeto/w64devkit/releases) is the
tested choice and also bundles `cmake` and `ninja`. MSYS2 UCRT64 GCC works too.

From a PowerShell prompt in the repository root:

```powershell
pwsh -File .\scripts\windows\setup.ps1    # fetch dependencies, build raylib
pwsh -File .\scripts\windows\build.ps1    # build axiom.exe and axiom_tests.exe
pwsh -File .\scripts\windows\run.ps1      # launch the game
pwsh -File .\scripts\windows\test.ps1     # run the acceptance suite
pwsh -File .\scripts\windows\package.ps1  # stage dist\Axiom-Windows-x64 + zip
```

Notes:

- `axiom.exe` is statically linked against the Lean runtime, raylib and the C
  runtime; it needs no DLLs beyond Windows itself.
- Lean 4 for Windows and raylib use the UCRT. w64devkit's GCC defaults to the
  legacy MSVCRT, so the scripts pass `-mcrtdll=ucrt` (`AXIOM_WIN_CRT_FLAG`) to
  every native compile and to the final link. Mixing the two CRTs crashes inside
  raylib's `TraceLog`.
- The macOS Retina maximize workaround in `Main.lean` is disabled on Windows.
- Saves live at `%APPDATA%\Axiom\first-light.axm`. Invalid saves are moved aside
  rather than overwritten.
- QA modes (`--qa-title`, `--qa-play`, `--qa-interact`, `--qa-perf`, ...) write
  screenshots and metrics to `%TEMP%\axiom-qa` instead of `/tmp`.

## Explore the code

| File | Responsibility |
|---|---|
| [`Main.lean`](Main.lean) | Game loop, input, and screens |
| [`Axiom/World.lean`](Axiom/World.lean) | Voxels, terrain, cave, and landmark |
| [`Axiom/Textures.lean`](Axiom/Textures.lean) | Procedural pixel-art block atlas painted in Lean |
| [`Axiom/Proofs.lean`](Axiom/Proofs.lean) | Machine-checked world invariants (voxel index, section grid) |
| [`Axiom/Physics.lean`](Axiom/Physics.lean) | Movement, collision, and targeting |
| [`Axiom/Mesh.lean`](Axiom/Mesh.lean) | Voxel faces and GPU-ready geometry |
| [`Axiom/Render.lean`](Axiom/Render.lean) | World presentation, sky, HUD, and menus |
| [`Axiom/Save.lean`](Axiom/Save.lean) | Validated, versioned saves |
| [`Axiom/Audio.lean`](Axiom/Audio.lean) | Procedural sound generation |
| [`Tests.lean`](Tests.lean) | Deterministic acceptance tests |
| [`assets/ui-font.ttf`](assets/ui-font.ttf) | Subset of Noto Sans SC (OFL-1.1) for the Chinese UI |

For the full frame pipeline, see
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## Test and package

```bash
# Run the acceptance suite
LEAN_CC=/usr/bin/clang lake build axiom_tests
LEAN_CC=/usr/bin/clang lake exe axiom_tests

# Build the macOS app
./scripts/package.sh
codesign --verify --deep --strict dist/Axiom.app

# Create a release ZIP and checksum
./scripts/release.sh
```

Saves live at `~/Library/Application Support/Axiom/first-light.axm`. Invalid
saves are moved aside rather than overwritten.

## Contributing and license

Contributions are welcome; see [`CONTRIBUTING.md`](.github/CONTRIBUTING.md) and the
[`roadmap`](docs/ROADMAP.md). Report security issues using
[`SECURITY.md`](.github/SECURITY.md).

Axiom is released under the [MIT License](LICENSE). Third-party licenses are
listed in [`THIRD_PARTY_NOTICES.md`](docs/THIRD_PARTY_NOTICES.md). No third-party art
or audio assets are included.
