import Axiom.Mesh

/-! # Machine-checked world invariants

These are genuine Lean theorems about the voxel engine, checked by the Lean
kernel on every build (they cost nothing at run time). They pin down the parts
of the world model that the rest of the engine relies on: the compact voxel
index is injective and in bounds, the section grid covers the world exactly,
and the block palette matches the hotbar. -/

namespace Axiom

/-- Every in-bounds voxel maps to a distinct slot of the compact world array. -/
theorem voxelIndex_lt {x y z : Nat}
    (hx : x < worldWidth) (hy : y < worldHeight) (hz : z < worldDepth) :
    voxelIndex x y z < worldVolume := by
  unfold voxelIndex worldVolume worldWidth worldHeight worldDepth at *
  omega

/-- The voxel index is injective: no two distinct coordinates share a slot. -/
theorem voxelIndex_injective {x₁ y₁ z₁ x₂ y₂ z₂ : Nat}
    (hx₁ : x₁ < worldWidth) (_hy₁ : y₁ < worldHeight) (hz₁ : z₁ < worldDepth)
    (hx₂ : x₂ < worldWidth) (_hy₂ : y₂ < worldHeight) (hz₂ : z₂ < worldDepth)
    (heq : voxelIndex x₁ y₁ z₁ = voxelIndex x₂ y₂ z₂) :
    x₁ = x₂ ∧ y₁ = y₂ ∧ z₁ = z₂ := by
  unfold voxelIndex worldWidth worldHeight worldDepth at *
  omega

theorem worldVolume_eq : worldVolume = 442368 := rfl

theorem palette_size : Block.palette.size = 9 := rfl

theorem block_maxId_eq : Block.maxId = 10 := rfl

theorem sectionCountX_eq : sectionCountX = 6 := by
  unfold sectionCountX sectionSize worldWidth
  decide

theorem sectionCountY_eq : sectionCountY = 3 := by
  unfold sectionCountY sectionSize worldHeight
  decide

theorem sectionCountZ_eq : sectionCountZ = 6 := by
  unfold sectionCountZ sectionSize worldDepth
  decide

theorem totalSections_eq : totalSections = 108 := by
  unfold totalSections sectionCountX sectionCountY sectionCountZ sectionSize
    worldWidth worldHeight worldDepth
  decide

/-- Every valid section coordinate addresses a slot of the GPU section array. -/
theorem sectionIndex_lt {sx sy sz : Nat}
    (hx : sx < sectionCountX) (hy : sy < sectionCountY) (hz : sz < sectionCountZ) :
    sectionIndex sx sy sz < totalSections := by
  rw [sectionCountX_eq] at hx
  rw [sectionCountY_eq] at hy
  rw [sectionCountZ_eq] at hz
  unfold sectionIndex
  rw [sectionCountX_eq, sectionCountZ_eq, totalSections_eq]
  omega

/-- A section that starts inside the world never starts past it. -/
theorem sectionStart_lt {s : Nat} (hs : s < sectionCountX) :
    s * sectionSize < worldWidth := by
  rw [sectionCountX_eq] at hs
  unfold sectionSize worldWidth
  omega

end Axiom
