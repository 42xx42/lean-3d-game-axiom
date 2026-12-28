import Lake

open Lake DSL

def isWindows : Bool := System.Platform.isWindows

/-- C compiler used for the native Raylib.lean / Pod bindings on Windows.
It is taken from `LEAN_CC` (set by `scripts/windows/env.ps1`). -/
def windowsCc : String :=
  (run_io (IO.getEnv "LEAN_CC")).getD "gcc"

/-- w64devkit ships a GCC patched with `-mcrtdll=`, so the CRT can be chosen on
the command line. Other MinGW-w64 distributions (MSYS2 UCRT64, winlibs UCRT)
already target the UCRT natively and reject the flag. -/
def windowsIsW64devkit : Bool :=
  ((windowsCc.toLower.splitOn "w64devkit").length > 1)

/-- Extra CRT selector for the w64devkit toolchain (`-mcrtdll=ucrt`), overridable
through `AXIOM_WIN_CRT_FLAG`. The Lean 4 Windows runtime and the Raylib build
both target the UCRT, so every native object must agree on it. -/
def windowsCrtFlag : String :=
  match run_io (IO.getEnv "AXIOM_WIN_CRT_FLAG") with
  | some flag => flag
  | none => if windowsIsW64devkit then "-mcrtdll=ucrt" else ""

/-- The GCC runtime directory next to `windowsCc` (`<root>/bin/gcc.exe` and
`<root>/lib`). It must be searched before Lean's own `lib` directory, otherwise
`-lmsvcrt` resolves to the toolchain's import library, which lacks the
`stat64i32` symbol that raylib references. -/
def windowsCcLibDir : Array String :=
  match (System.FilePath.mk windowsCc).parent.bind (·.parent) with
  | some root => #[s!"-L{(root / "lib").toString}"]
  | none => #[]

/-- Raylib.lean options. On macOS the upstream clang toolchain is used; on
Windows the C compiler comes from `LEAN_CC`, so `cc` is only overridden there. -/
def raylibOptions :=
  let base := NameMap.empty
    |>.insert `raylib "custom"
    |>.insert `cflags
      ("-I.lake/packages/raylib/raylib/build/raylib/include -I.lake/packages/raylib/raylib/src/external/glfw/include"
        ++ (if isWindows && !windowsCrtFlag.isEmpty then " " ++ windowsCrtFlag else ""))
  if isWindows then base.insert `cc windowsCc else base.insert `cc "/usr/bin/clang"

require raylib from git
  "https://github.com/KislyjKisel/Raylib.lean" @ "054884afbc8bc65e1df438db2b2ffdabcad427c8"
  with raylibOptions

package "axiom" {
  leanOptions := #[⟨`autoImplicit, false⟩]
}

lean_lib Axiom

def leanSystemLibDir := run_io
  (Option.map (·.systemLibDir)) <$> Lake.findLeanInstall?

def platformLinkArgs : Array String :=
  if isWindows then
    (if windowsCrtFlag.isEmpty then #[] else #[windowsCrtFlag])
    -- MSYS2's UCRT64 toolchain provides an import library for libgmp-10.dll,
    -- which would make Axiom.exe depend on a DLL that is not part of the
    -- release zip. Link Lean's static libgmp.a instead so the exe stays
    -- self-contained. w64devkit has no GMP at all and already links the
    -- static archive.
    -- `--whole-archive` forces every member of libgmp.a to be linked here (the
    -- Lean libraries that need GMP come later on the link line, so a plain
    -- -lgmp at this position would pull nothing and the trailing -lgmp would
    -- pick MSYS2's import library instead).
    ++ (if windowsIsW64devkit then #[]
        else #["-Wl,-Bstatic", "-Wl,--whole-archive", "-lgmp", "-Wl,--no-whole-archive", "-Wl,-Bdynamic"])
    ++ #[
      "-L.lake/packages/raylib/raylib/build/raylib",
      "-lraylib",
      "-lopengl32",
      "-lgdi32",
      "-lwinmm",
      "-lshell32",
      "-luser32",
      "-lole32"
    ]
  else
    #[
      "-mmacosx-version-min=26.0",
      "-L.lake/packages/raylib/raylib/build/raylib",
      "-lraylib",
      "-framework", "CoreVideo",
      "-framework", "IOKit",
      "-framework", "Cocoa",
      "-framework", "GLUT",
      "-framework", "OpenGL"
    ]

def nativeLinkArgs : Array String :=
  (if isWindows then windowsCcLibDir else #[])
  ++ (match leanSystemLibDir with
      | none => #[]
      | some libDir => #[s!"-L{libDir}"])
  ++ platformLinkArgs

@[default_target]
lean_exe "axiom" {
  root := `Main
  moreLinkArgs := nativeLinkArgs
}

lean_exe "axiom_tests" {
  root := `Tests
  moreLinkArgs := nativeLinkArgs
}
