import Lake

open Lake DSL

/-- C compiler for the native Raylib.lean / Pod bindings. The web build itself
compiles the Lean-generated C with Emscripten (see `scripts/web/build.sh`). -/
def defaultCc : String :=
  match run_io (IO.getEnv "LEAN_CC") with
  | some cc => cc
  | none => if System.Platform.isWindows then "gcc" else "/usr/bin/clang"

def raylibOptions :=
  NameMap.empty
    |>.insert `cc defaultCc
    |>.insert `raylib "custom"
    |>.insert `cflags
      "-I.lake/packages/raylib/raylib/build/raylib/include -I.lake/packages/raylib/raylib/src/external/glfw/include"

-- Raylib.lean at the last revision that builds with Lean 4.15.0, the newest
-- Lean release that ships an official `linux_wasm32` runtime toolchain.
require raylib from git
  "https://github.com/KislyjKisel/Raylib.lean" @ "52f0a27aaf7068c4422fefa1e1e07cb7bb20c90a"
  with raylibOptions

package "axiom" {
  leanOptions := #[⟨`autoImplicit, false⟩]
}

lean_lib Axiom

@[default_target]
lean_exe "axiom" {
  root := `Main
}

lean_exe "axiom_tests" {
  root := `Tests
}
