import Axiom.Physics
import Raylib

open Raymath
open Pod (Float32)

namespace Axiom

structure Particle where
  position : Vector3
  velocity : Vector3
  color : Rgba
  life : Float32
  size : Float32

@[inline] def particleRandom (seed i salt : Nat) : Float32 :=
  let raw := (hash2 (UInt64.ofNat seed + 0xeffec7) (i + salt * 101) (salt + i * 19) % 2001).toNat
  raw.toFloat32 / 1000 - 1

def spawnBlockParticles (block : UInt8) (x y z seed count : Nat) : Array Particle := Id.run do
  let mut particles := #[]
  let base := Block.color block
  for i in [0:count] do
    let rx := particleRandom seed i 1
    let ry := particleRandom seed i 2
    let rz := particleRandom seed i 3
    let speed := 1.7 + (particleRandom seed i 4 + 1) * 1.4
    let position : Vector3 := ⟨x.toFloat32 + 0.5 + rx * 0.28,
      y.toFloat32 + 0.5 + ry * 0.28, z.toFloat32 + 0.5 + rz * 0.28⟩
    let velocity : Vector3 := ⟨rx * speed, (0.7 + ry.abs) * speed, rz * speed⟩
    particles := particles.push {
      position
      velocity
      color := base
      life := 0.38 + (particleRandom seed i 5 + 1) * 0.17
      size := 0.07 + (particleRandom seed i 6 + 1) * 0.035
    }
  return particles

def updateParticles (particles : Array Particle) (dtRaw : Float32) : Array Particle := Id.run do
  let dt := min 0.033 dtRaw
  let mut alive := #[]
  for particle in particles do
    let life := particle.life - dt
    if life > 0 then
      let velocity : Vector3 := ⟨particle.velocity.x * 0.985,
        particle.velocity.y - 10.5 * dt, particle.velocity.z * 0.985⟩
      alive := alive.push {
        particle with
        position := vadd particle.position (vmul velocity dt)
        velocity := velocity
        life := life
      }
  return alive

def drawParticles (particles : Array Particle) : BaseIO Unit := do
  for particle in particles do
    let alpha := UInt8.ofNat (min 255 (80 + (particle.life * 310).toUInt32.toNat))
    let color := Raylib.Color.fromRgba particle.color.r particle.color.g particle.color.b alpha
    Raylib.drawCubeV particle.position ⟨particle.size, particle.size, particle.size⟩ color

/-- Number of drifting light motes (pollen by day, fireflies at dusk) drawn
around the player. They are a pure function of time and position, so they need
no simulation state and are computed entirely in Lean. -/
def moteCount : Nat := 44

def drawAmbientMotes (time : Float32) (player : Player) : BaseIO Unit := do
  let center := player.eye
  for i in [0:moteCount] do
    let fi := i.toFloat32
    let seed := i * 131
    let phase := (hash2 0x307e seed 3 % 628).toNat.toFloat32 / 100
    let radius := 3.2 + (hash2 0x307e seed 7 % 58).toNat.toFloat32 / 10
    let lift := 0.6 + (hash2 0x307e seed 11 % 48).toNat.toFloat32 / 10
    let angle := time * (0.22 + (i % 4).toFloat32 * 0.07) + phase
    let bx := center.x + (angle + fi).sin * radius
    let bz := center.z + (angle * 0.7 + fi * 1.3).cos * radius
    let by := center.y - 1.1 + (time * 0.55 + phase).sin * lift * 0.5 + lift * 0.3
    let pulse := 0.5 + 0.5 * (time * 2.3 + phase * 3).sin
    let alpha := UInt8.ofNat (min 205 (36 + pulse * 130).toUInt32.toNat)
    let size := 0.032 + (i % 3).toFloat32 * 0.013
    let color :=
      if i % 3 == 0 then Raylib.Color.fromRgba 255 226 150 alpha
      else if i % 3 == 1 then Raylib.Color.fromRgba 196 240 214 alpha
      else Raylib.Color.fromRgba 255 244 214 alpha
    Raylib.drawCubeV ⟨bx, by, bz⟩ ⟨size, size, size⟩ color

end Axiom
