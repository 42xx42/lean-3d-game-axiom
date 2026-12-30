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

# 2b. Patch raylib's web platform:
#   - drop the per-call GetWindowScaleDPI warning;
#   - latch key/mouse presses that start and end between two polls. The game
#     loop yields with Asyncify (emscripten_sleep), so a fast tap can deliver
#     keydown+keyup before the next frame reads the input state, which
#     IsKeyPressed()/IsMouseButtonPressed() would otherwise never see.
echo "==> patching raylib web platform (warning + input latch)"
python3 - "$RAYLIB_DIR/src/platforms/rcore_web.c" <<'PY'
import io, sys

path = sys.argv[1]
src = io.open(path, encoding="utf-8").read()

src = src.replace(
    '    TRACELOG(LOG_WARNING, "GetWindowScaleDPI() not implemented on target platform");\n', "")

latch_decl = """// Press latches for fast taps that start and end between two input polls.
static bool webKeyPressedSincePoll[MAX_KEYBOARD_KEYS];
static bool webKeyReleasedSincePoll[MAX_KEYBOARD_KEYS];
static bool webMousePressedSincePoll[MAX_MOUSE_BUTTONS];
static bool webMouseReleasedSincePoll[MAX_MOUSE_BUTTONS];

// Register all input events
void PollInputEvents(void)"""
marker = "// Register all input events\nvoid PollInputEvents(void)"
assert marker in src, "PollInputEvents marker missing"
src = src.replace(marker, latch_decl, 1)

old_keys = """    // Register previous keys states
    for (int i = 0; i < MAX_KEYBOARD_KEYS; i++)
    {
        CORE.Input.Keyboard.previousKeyState[i] = CORE.Input.Keyboard.currentKeyState[i];
        CORE.Input.Keyboard.keyRepeatInFrame[i] = 0;
    }

    // Register previous mouse states
    for (int i = 0; i < MAX_MOUSE_BUTTONS; i++) CORE.Input.Mouse.previousButtonState[i] = CORE.Input.Mouse.currentButtonState[i];
"""
new_keys = """    // Register previous keys states
    for (int i = 0; i < MAX_KEYBOARD_KEYS; i++)
    {
        CORE.Input.Keyboard.previousKeyState[i] = CORE.Input.Keyboard.currentKeyState[i];
        if (webKeyPressedSincePoll[i])
        {
            webKeyPressedSincePoll[i] = false;
            if (webKeyReleasedSincePoll[i])
            {
                // Press and release both landed before this poll: the frame
                // that just read the pressed state keeps it, release after.
                webKeyReleasedSincePoll[i] = false;
                CORE.Input.Keyboard.currentKeyState[i] = 0;
            }
        }
        CORE.Input.Keyboard.keyRepeatInFrame[i] = 0;
    }

    // Register previous mouse states
    for (int i = 0; i < MAX_MOUSE_BUTTONS; i++)
    {
        CORE.Input.Mouse.previousButtonState[i] = CORE.Input.Mouse.currentButtonState[i];
        if (webMousePressedSincePoll[i])
        {
            webMousePressedSincePoll[i] = false;
            if (webMouseReleasedSincePoll[i])
            {
                webMouseReleasedSincePoll[i] = false;
                CORE.Input.Mouse.currentButtonState[i] = 0;
            }
        }
    }
"""
assert old_keys in src, "key state loop missing"
src = src.replace(old_keys, new_keys, 1)

old_keycb = """    if (action == GLFW_RELEASE) CORE.Input.Keyboard.currentKeyState[key] = 0;
    else if(action == GLFW_PRESS) CORE.Input.Keyboard.currentKeyState[key] = 1;
    else if(action == GLFW_REPEAT) CORE.Input.Keyboard.keyRepeatInFrame[key] = 1;
"""
new_keycb = """    if (action == GLFW_RELEASE)
    {
        if (webKeyPressedSincePoll[key]) webKeyReleasedSincePoll[key] = true;
        else CORE.Input.Keyboard.currentKeyState[key] = 0;
    }
    else if (action == GLFW_PRESS)
    {
        webKeyPressedSincePoll[key] = true;
        webKeyReleasedSincePoll[key] = false;
        CORE.Input.Keyboard.currentKeyState[key] = 1;
    }
    else if (action == GLFW_REPEAT) CORE.Input.Keyboard.keyRepeatInFrame[key] = 1;
"""
assert old_keycb in src, "KeyCallback body missing"
src = src.replace(old_keycb, new_keycb, 1)

old_mouse = """    CORE.Input.Mouse.currentButtonState[button] = action;
    CORE.Input.Touch.currentTouchState[button] = action;
"""
new_mouse = """    if (action == GLFW_RELEASE)
    {
        if (webMousePressedSincePoll[button]) webMouseReleasedSincePoll[button] = true;
        else CORE.Input.Mouse.currentButtonState[button] = 0;
    }
    else
    {
        webMousePressedSincePoll[button] = true;
        webMouseReleasedSincePoll[button] = false;
        CORE.Input.Mouse.currentButtonState[button] = 1;
    }
    CORE.Input.Touch.currentTouchState[button] = action;
"""
assert old_mouse in src, "MouseButtonCallback body missing"
src = src.replace(old_mouse, new_mouse, 1)

io.open(path, "w", encoding="utf-8", newline="\n").write(src)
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
