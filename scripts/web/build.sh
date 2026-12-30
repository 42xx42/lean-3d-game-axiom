#!/usr/bin/env bash
# Builds the browser (WebAssembly) version of Axiom into dist-web/.
#
# Requirements:
#   - Lean 4.15.0 via elan (pinned in lean-toolchain)
#   - Emscripten SDK 3.1.44 (emcc / emcmake on PATH) -- the version the Lean
#     4.15.0 wasm32 runtime libraries were built with
#   - the Lean 4.15.0 wasm32 toolchain unpacked somewhere, pointed to by
#     $LEAN_WASM_TOOLCHAIN (contains include/ and lib/lean/)
#   - cmake, ninja, curl, tar
set -euo pipefail

cd "$(dirname "$0")/../.."
ROOT="$PWD"

RAYLIB_COMMIT="a145779e215772cbcbb7d68e74fdf927264facc1"
RAYLIB_DIR="$ROOT/.lake/packages/raylib/raylib"
# raylib for the browser lives in its own build directory: Lake builds the
# native raylib (for Raylib.lean's FFI shims) in $RAYLIB_DIR/build and would
# otherwise overwrite the wasm library.
WEB_BUILD="$ROOT/.lake/web/raylib-build"
DIST="$ROOT/dist-web"

: "${LEAN_WASM_TOOLCHAIN:?set LEAN_WASM_TOOLCHAIN to the unpacked lean-4.15.0-linux_wasm32 directory}"
if [ ! -f "$LEAN_WASM_TOOLCHAIN/lib/lean/libInit.a" ]; then
  echo "error: $LEAN_WASM_TOOLCHAIN does not look like the Lean wasm32 toolchain" >&2
  exit 1
fi

echo "==> toolchain"
emcc --version | head -1
cmake --version | head -1
lake --version | head -1
echo "    wasm runtime: $LEAN_WASM_TOOLCHAIN"
echo "    wasm runtime libs: $(ls "$LEAN_WASM_TOOLCHAIN/lib/lean" | tr '\n' ' ')"

# 1. Lake dependencies (the manifest pins Raylib.lean 52f0a27 and friends).
if [ ! -f .lake/packages/raylib/lakefile.lean ]; then
  echo "==> fetching Lake dependencies"
  lake update
fi

# 2. Pinned raylib source.
if [ ! -f "$RAYLIB_DIR/src/raylib.h" ]; then
  echo "==> fetching raylib $RAYLIB_COMMIT"
  mkdir -p "$RAYLIB_DIR"
  if ! git -C .lake/packages/raylib submodule update --init --force raylib 2>/dev/null || [ ! -f "$RAYLIB_DIR/src/raylib.h" ]; then
    curl -sSL --retry 4 --retry-all-errors -o /tmp/raylib.tar.gz \
      "https://codeload.github.com/raysan5/raylib/tar.gz/$RAYLIB_COMMIT"
    tar -xzf /tmp/raylib.tar.gz -C "$RAYLIB_DIR" --strip-components=1
  fi
fi

# 2b. Emscripten 3.1.44 + pthreads: the plain emscripten_set_*_callback()
# helpers register the callback on the "calling thread" context, whose JS glue
# asserts (PThread.currentProxiedOperationCallerThread) when called on the
# main thread of a pthreads build. raylib registers all of its browser input
# callbacks that way, so pin them to the main browser thread explicitly.
#
# Also drop the per-call warning from raylib's web GetWindowScaleDPI stub: the
# HUD layout asks for the scale several times per frame, which would otherwise
# flood the browser console (and slow the frame down) at 60 fps.
echo "==> patching raylib web platform (callbacks, GetWindowScaleDPI warning)"
python3 - "$RAYLIB_DIR/src/platforms/rcore_web.c" <<'PY'
import io, re, sys
path = sys.argv[1]
src = io.open(path, encoding="utf-8").read()
patched, count = re.subn(
    r"emscripten_set_(\w+?)_callback\(([^;]*?)\);",
    r"emscripten_set_\1_callback_on_thread(\2, EM_CALLBACK_THREAD_CONTEXT_MAIN_BROWSER_THREAD);",
    src)
patched = patched.replace(
    '    TRACELOG(LOG_WARNING, "GetWindowScaleDPI() not implemented on target platform");\n', "")
if patched != src:
    io.open(path, "w", encoding="utf-8", newline="\n").write(patched)
print(f"    patched {count} callback registrations")
PY

# 3. raylib for the web (static WebAssembly library).
echo "==> building raylib (PLATFORM=Web)"
emcmake cmake -S "$RAYLIB_DIR" -B "$WEB_BUILD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_EXAMPLES=OFF \
  -DCUSTOMIZE_BUILD=ON \
  -DWITH_PIC=ON \
  -DPLATFORM=Web \
  -DCMAKE_C_FLAGS="-pthread"
cmake --build "$WEB_BUILD"

# Raylib.lean is required with `raylib custom`, so it does not build raylib
# itself; it only expects the public headers in $RAYLIB_DIR/build/raylib/include
# when it compiles its native FFI shims with clang. Those shims are needed to
# elaborate/compile the Lean bindings (the web link uses the wasm raylib built
# above), and the headers are the same for every platform.
mkdir -p "$RAYLIB_DIR/build/raylib/include"
cp "$WEB_BUILD/raylib/include/"*.h "$RAYLIB_DIR/build/raylib/include/"

# 4. Lean -> portable C (the same C the native build compiles; emcc compiles it
#    for wasm32 and links it against the prebuilt wasm32 runtime).
echo "==> compiling Lean to C"
lake build Main

# 5. Link the whole game with Emscripten.
echo "==> linking with emcc"
mkdir -p "$DIST"

mapfile -t LEAN_C < <(find .lake/build/ir .lake/packages/*/.lake/build/ir -name '*.c' 2>/dev/null | sort)
# Raylib.lean's `glfw.c` bindings are not used by Axiom (the game only uses the
# core raylib API), so they are left out of the link; that also removes the
# need for a hand-written glfwGetError shim.
RAYLIB_FFI_C=(
  .lake/packages/raylib/src/native/structures.c
  .lake/packages/raylib/src/native/functions.c
  .lake/packages/raylib/src/native/callbacks.c
  .lake/packages/raylib/src/native/raymath.c
)
mapfile -t POD_FFI_C < <(ls .lake/packages/pod/src/native/*.c)

echo "    ${#LEAN_C[@]} Lean C files, ${#RAYLIB_FFI_C[@]} raylib FFI files, ${#POD_FFI_C[@]} Pod FFI files"

# Flags follow Raylib.lean's own web build (`lake buildWeb`): the Lean wasm32
# runtime is prebuilt with -pthread and Asyncify is required for raylib's
# synchronous web loop (WindowShouldClose yields with emscripten_sleep).
# -flto and -sMAIN_MODULE=1 are left out on purpose: without them the link is
# much lighter (each C file is compiled separately instead of one huge LTO
# link) and avoids the experimental MAIN_MODULE + pthreads combination.
# -fwasm-exceptions is deliberately not passed either: the game's generated C
# has no exception handling of its own, and Asyncify is incompatible with it.
# ASYNCIFY_IGNORE_INDIRECT=1: the only suspending call (raylib's
# WindowShouldClose -> emscripten_sleep) is reached from main() purely through
# direct C calls (main -> _lean_main -> l_Main_main -> ... -> WindowShouldClose).
# Without this flag binaryen has to assume every address-taken function can
# suspend, instruments nearly the whole Lean runtime and exhausts the runner's
# memory; with it only the handful of functions on that chain are instrumented.
emcc -o "$DIST/index.html" \
  -O1 -pthread \
  -sUSE_GLFW=3 \
  -sASYNCIFY \
  -sASYNCIFY_IGNORE_INDIRECT=1 \
  -sASYNCIFY_STACK_SIZE=1048576 \
  -sALLOW_MEMORY_GROWTH=1 \
  -sPTHREAD_POOL_SIZE=2 \
  -sSTACK_SIZE=8388608 \
  -sFORCE_FILESYSTEM=1 \
  -sEXPORTED_RUNTIME_METHODS=FS \
  -sASSERTIONS=1 \
  -I"$LEAN_WASM_TOOLCHAIN/include" \
  -I.lake/packages/raylib/src/native/include \
  -I.lake/packages/pod/src/native/include \
  -I"$WEB_BUILD/raylib/include" \
  -I"$RAYLIB_DIR/src/external/glfw/include" \
  --shell-file "$ROOT/web/shell.html" \
  --embed-file "$ROOT/assets/ui-font.ttf@/assets/ui-font.ttf" \
  "${LEAN_C[@]}" "${RAYLIB_FFI_C[@]}" "${POD_FFI_C[@]}" \
  "$ROOT/web/uv_stubs.c" \
  -L"$LEAN_WASM_TOOLCHAIN/lib/lean" \
  -L"$WEB_BUILD/raylib" \
  -lInit -lLean -lleancpp -lleanrt -lStd -lraylib

# 6. Static assets that live next to the generated index.html/index.js/index.wasm.
cp "$ROOT/web/coi-serviceworker.js" "$DIST/coi-serviceworker.js"
cp "$ROOT/web/COI-SERVICEWORKER-LICENSE.txt" "$DIST/COI-SERVICEWORKER-LICENSE.txt"
cp "$ROOT/LICENSE" "$DIST/LICENSE-Axiom.txt"
cp "$ROOT/assets/OFL.txt" "$DIST/LICENSE-NotoSansSC-OFL.txt"

echo "==> web bundle:"
ls -la "$DIST"
