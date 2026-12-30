#!/usr/bin/env bash
# Builds the single-threaded WebAssembly module used by the linux.do MApp
# (micro app) port. Unlike scripts/web/build.sh this build has no pthreads:
# MApps run in a normal iframe, where SharedArrayBuffer / cross-origin
# isolation are not available.
#
# Output: dist-mapp/axiom.js + dist-mapp/axiom.wasm (ES module factory
# `createAxiomModule`), to be bundled by the MApp front-end in mapp/.
set -euo pipefail

cd "$(dirname "$0")/../.."
ROOT="$PWD"

RAYLIB_COMMIT="a145779e215772cbcbb7d68e74fdf927264facc1"
RAYLIB_DIR="$ROOT/.lake/packages/raylib/raylib"
WEB_BUILD="$ROOT/.lake/mapp/raylib-build"
DIST="$ROOT/dist-mapp"

: "${LEAN_WASM_TOOLCHAIN:?set LEAN_WASM_TOOLCHAIN to the unpacked lean-4.15.0-linux_wasm32 directory}"
if [ ! -f "$LEAN_WASM_TOOLCHAIN/lib/lean/libInit.a" ]; then
  echo "error: $LEAN_WASM_TOOLCHAIN does not look like the Lean wasm32 toolchain" >&2
  exit 1
fi

echo "==> toolchain"
emcc --version | head -1
cmake --version | head -1
lake --version | head -1

# 1. Lake dependencies.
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

# 2b. Drop the per-call warning from raylib's web GetWindowScaleDPI stub.
echo "==> patching raylib web platform (GetWindowScaleDPI warning)"
python3 - "$RAYLIB_DIR/src/platforms/rcore_web.c" <<'PY'
import io, sys
path = sys.argv[1]
src = io.open(path, encoding="utf-8").read()
patched = src.replace(
    '    TRACELOG(LOG_WARNING, "GetWindowScaleDPI() not implemented on target platform");\n', "")
if patched != src:
    io.open(path, "w", encoding="utf-8", newline="\n").write(patched)
print("    patched")
PY

# 3. raylib for the web (single-threaded static WebAssembly library).
echo "==> building raylib (PLATFORM=Web, single-threaded)"
emcmake cmake -S "$RAYLIB_DIR" -B "$WEB_BUILD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_EXAMPLES=OFF \
  -DCUSTOMIZE_BUILD=ON \
  -DWITH_PIC=ON \
  -DPLATFORM=Web
cmake --build "$WEB_BUILD"

mkdir -p "$RAYLIB_DIR/build/raylib/include"
cp "$WEB_BUILD/raylib/include/"*.h "$RAYLIB_DIR/build/raylib/include/"

# 4. Lean -> portable C.
echo "==> compiling Lean to C"
lake build Main

# 5. Link the whole game with Emscripten (no -pthread, no shared memory).
echo "==> linking with emcc (single-threaded)"
mkdir -p "$DIST"

mapfile -t LEAN_C < <(find .lake/build/ir .lake/packages/*/.lake/build/ir -name '*.c' 2>/dev/null | sort)
RAYLIB_FFI_C=(
  .lake/packages/raylib/src/native/structures.c
  .lake/packages/raylib/src/native/functions.c
  .lake/packages/raylib/src/native/callbacks.c
  .lake/packages/raylib/src/native/raymath.c
)
mapfile -t POD_FFI_C < <(ls .lake/packages/pod/src/native/*.c)

echo "    ${#LEAN_C[@]} Lean C files, ${#RAYLIB_FFI_C[@]} raylib FFI files, ${#POD_FFI_C[@]} Pod FFI files"

emcc -o "$DIST/axiom.js" \
  -O1 \
  -sUSE_GLFW=3 \
  -sASYNCIFY \
  -sASYNCIFY_IGNORE_INDIRECT=1 \
  -sASYNCIFY_STACK_SIZE=1048576 \
  -sALLOW_MEMORY_GROWTH=1 \
  -sSTACK_SIZE=8388608 \
  -sFORCE_FILESYSTEM=1 \
  -sEXPORTED_RUNTIME_METHODS=FS \
  -sMODULARIZE=1 \
  -sEXPORT_NAME=createAxiomModule \
  -sEXPORT_ES6=1 \
  -sENVIRONMENT=web \
  -sASSERTIONS=1 \
  -I"$LEAN_WASM_TOOLCHAIN/include" \
  -I.lake/packages/raylib/src/native/include \
  -I.lake/packages/pod/src/native/include \
  -I"$WEB_BUILD/raylib/include" \
  -I"$RAYLIB_DIR/src/external/glfw/include" \
  --embed-file "$ROOT/assets/ui-font.ttf@/assets/ui-font.ttf" \
  "${LEAN_C[@]}" "${RAYLIB_FFI_C[@]}" "${POD_FFI_C[@]}" \
  "$ROOT/web/uv_stubs.c" \
  -L"$LEAN_WASM_TOOLCHAIN/lib/lean" \
  -L"$WEB_BUILD/raylib" \
  -lInit -lLean -lleancpp -lleanrt -lStd -lraylib

echo "==> mapp wasm bundle:"
ls -la "$DIST"
