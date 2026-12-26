import Pod

/-! # Lean 4.15 compatibility shims

The web build targets Lean 4.15.0, the newest Lean release that ships an
official `linux_wasm32` runtime toolchain. On 4.15 the 32-bit float type lives
in the `Pod` package (`Pod.Float32`) rather than in `Init`, and a few helpers
that the game sources use were only added to core later. This module provides
the missing names so the rest of the code reads the same on every target.
-/

namespace Pod.Float32

/-- Reinterpret a raw 32-bit pattern as a `Float32`. -/
def ofBits (bits : UInt32) : Float32 := ⟨bits⟩

/-- Raw 32-bit pattern of a `Float32`. -/
@[inline] def toBits (value : Float32) : UInt32 := value.bits

end Pod.Float32

namespace Int32

/-- Convert a signed 32-bit integer to `Float32`. -/
@[inline] def toFloat32 (value : Int32) : Pod.Float32 := Pod.Int32.toFloat32 value

/-- Natural number for non-negative values, `0` for negative ones. -/
@[inline] def toNatClampNeg (value : Int32) : Nat :=
  if value.toInt < 0 then 0 else value.toNat

end Int32

namespace UInt32

/-- Reinterpret the 32 bits of a `UInt32` as a signed `Int32`. -/
@[inline] def toInt32 (value : UInt32) : Int32 := Int32.ofNat value.toNat

end UInt32
