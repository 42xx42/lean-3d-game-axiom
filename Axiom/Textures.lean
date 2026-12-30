import Axiom.World
import Raylib

open Pod (Float32)

namespace Axiom

/-! # Procedural texture atlas

Every block face samples a 16 × 16 pixel-art tile from a single atlas that is
synthesised at start-up by Lean itself: no image files, no third-party art.
The atlas is 8 tiles wide and 2 tiles tall (128 × 32 pixels), uploaded once as
one GPU texture and multiplied with the per-vertex light/AO colours computed in
`Axiom.Mesh`. -/

def atlasTileSize : Nat := 16
def atlasCols : Nat := 8
def atlasRows : Nat := 2
def atlasWidth : Nat := atlasCols * atlasTileSize
def atlasHeight : Nat := atlasRows * atlasTileSize
def atlasTileCount : Nat := 16

/-- Tile indices used by `tileFor`. -/
def tileGrassTop : Nat := 0
def tileGrassSide : Nat := 1
def tileDirt : Nat := 2
def tileStone : Nat := 3
def tileSand : Nat := 4
def tileWoodTop : Nat := 5
def tileWoodSide : Nat := 6
def tileLeaves : Nat := 7
def tileMarble : Nat := 8
def tileBrick : Nat := 9
def tileGlow : Nat := 10
def tileBedrock : Nat := 11
def tileGrassFlowers : Nat := 12
def tileMossStone : Nat := 13

@[inline] def clampByte (value : Int) : UInt8 :=
  UInt8.ofNat (max 0 (min 255 value) |>.toNat)

@[inline] def mixByte (a b : UInt8) (t : Float32) : UInt8 :=
  UInt8.ofNat (min 255 (a.toFloat32 + (b.toFloat32 - a.toFloat32) * t).toUInt32.toNat)

def mixRgba (a b : Rgba) (t : Float32) : Rgba :=
  ⟨mixByte a.r b.r t, mixByte a.g b.g t, mixByte a.b b.b t, mixByte a.a b.a t⟩

/-- Shift all colour channels of `c` by `delta`, clamping to `[0, 255]`. -/
@[inline] def shiftRgba (c : Rgba) (delta : Int) : Rgba :=
  ⟨clampByte (Int.ofNat c.r.toNat + delta), clampByte (Int.ofNat c.g.toNat + delta),
    clampByte (Int.ofNat c.b.toNat + delta), c.a⟩

/-- Deterministic per-pixel noise in `[-500, 499]`. -/
@[inline] def pixelNoise (tile salt x y : Nat) : Int :=
  Int.ofNat ((hash2 (0x7e47 + UInt64.ofNat tile * 0x9e3779b1 + UInt64.ofNat salt * 0x85ebca77)
    (x + salt * 7) (y + salt * 13) % 1000).toNat) - 500

/-- Fine signed noise in `[-10, 10]`. -/
@[inline] def pixelGrain (tile x y : Nat) : Int :=
  pixelNoise tile 1 x y % 21 - 10

def grassTopColor (x y : Nat) : Rgba :=
  let speck := pixelNoise 0 2 x y
  if speck % 11 == 0 then ⟨134, 184, 104, 255⟩
  else if speck % 11 == 5 then ⟨84, 134, 78, 255⟩
  else shiftRgba ⟨102, 156, 90, 255⟩ (pixelGrain 0 x y / 3)

def stoneColor (x y : Nat) : Rgba :=
  let strata := if (y + (pixelNoise 3 4 x 0 % 2).toNat) % 5 == 0 then -14 else 0
  if pixelNoise 3 5 x y % 19 == 0 then ⟨146, 160, 166, 255⟩
  else if pixelNoise 3 6 x y % 23 == 0 then ⟨76, 88, 96, 255⟩
  else shiftRgba ⟨106, 120, 128, 255⟩ (pixelGrain 3 x y / 2 + strata)

/-- Colour of one pixel of one atlas tile. -/
def tileColor (tile x y : Nat) : Rgba :=
  let n := pixelGrain tile x y
  if tile == tileGrassTop then grassTopColor x y
  else if tile == tileGrassSide then
    let fringe := 3 + (pixelNoise tile 3 x 0 % 3).toNat
    if y < fringe then shiftRgba ⟨98, 150, 86, 255⟩ (n / 2)
    else
      if pixelNoise tile 4 x y % 11 == 0 then ⟨154, 140, 120, 255⟩
      else shiftRgba ⟨128, 92, 66, 255⟩ (n / 3)
  else if tile == tileDirt then
    if pixelNoise tile 2 x y % 13 == 0 then ⟨152, 112, 80, 255⟩
    else if pixelNoise tile 3 x y % 17 == 0 then ⟨98, 70, 52, 255⟩
    else shiftRgba ⟨126, 90, 64, 255⟩ (n / 2)
  else if tile == tileStone then stoneColor x y
  else if tile == tileSand then
    let ripple := if (y + (x / 4) % 2 * 2) % 4 == 0 then -10 else 0
    if pixelNoise tile 2 x y % 15 == 0 then ⟨244, 222, 170, 255⟩
    else shiftRgba ⟨222, 194, 134, 255⟩ (n / 3 + ripple)
  else if tile == tileWoodTop then
    if x == 0 || x == 15 || y == 0 || y == 15 then ⟨110, 72, 46, 255⟩
    else
      let dx := Int.ofNat x - 7
      let dy := Int.ofNat y - 7
      let ring := (dx * dx + dy * dy) / 9
      let base : Rgba := if ring % 2 == 0 then ⟨170, 124, 80, 255⟩ else ⟨128, 86, 56, 255⟩
      shiftRgba base (n / 4)
  else if tile == tileWoodSide then
    if x % 5 == 0 then ⟨100, 64, 40, 255⟩
    else if x % 7 == 3 then ⟨150, 104, 68, 255⟩
    else shiftRgba ⟨128, 84, 54, 255⟩ (n / 3 + (if pixelNoise tile 2 (x / 2) y % 7 == 0 then 8 else 0))
  else if tile == tileLeaves then
    let clump := pixelNoise tile 2 (x / 2) (y / 2)
    if clump % 11 == 0 then ⟨108, 164, 100, 255⟩
    else if clump % 11 == 5 then ⟨34, 78, 52, 255⟩
    else shiftRgba ⟨62, 120, 78, 255⟩ (n / 2)
  else if tile == tileMarble then
    let vein := (x * 3 + y * 5 + (pixelNoise tile 2 x y % 5).toNat * 2) % 17
    if vein == 0 || vein == 1 then ⟨186, 180, 168, 255⟩
    else if vein == 8 then ⟨242, 236, 216, 255⟩
    else shiftRgba ⟨224, 218, 200, 255⟩ (n / 4)
  else if tile == tileBrick then
    let row := y / 4
    let offset := (row % 2) * 4
    if y % 4 == 0 || (x + offset) % 8 == 0 then ⟨206, 192, 170, 255⟩
    else
      let brickShade := (pixelNoise tile 2 (x + offset) row % 9 - 4) * 3
      shiftRgba ⟨178, 90, 66, 255⟩ (n / 3 + brickShade)
  else if tile == tileGlow then
    let facet := (x + y * 2 + (pixelNoise tile 2 x y % 3).toNat) % 7
    if facet == 0 then ⟨255, 240, 176, 255⟩
    else if facet == 3 then ⟨230, 154, 52, 255⟩
    else shiftRgba ⟨255, 196, 82, 255⟩ (n / 5)
  else if tile == tileBedrock then
    if pixelNoise tile 2 x y % 7 == 0 then ⟨70, 76, 88, 255⟩
    else if pixelNoise tile 3 x y % 9 == 0 then ⟨30, 33, 40, 255⟩
    else shiftRgba ⟨46, 50, 58, 255⟩ (n / 3)
  else if tile == tileGrassFlowers then
    if (x == 3 && y == 4) || (x == 10 && y == 9) then ⟨255, 238, 176, 255⟩
    else if (x == 4 && y == 4) || (x == 11 && y == 9) || (x == 10 && y == 10) then ⟨240, 132, 98, 255⟩
    else if (x == 3 && y == 5) || (x == 9 && y == 10) then ⟨84, 134, 78, 255⟩
    else grassTopColor x y
  else if tile == tileMossStone then
    if pixelNoise tile 4 x y % 5 == 0 then ⟨96, 140, 92, 255⟩
    else stoneColor x y
  else grassTopColor x y

/-- Which atlas tile a block face uses. Top/bottom faces are `0`/`1`; sides are
`2..5`. Some variants are chosen from the block position so large surfaces do
not look stamped from a single stamp. -/
def tileFor (block : UInt8) (face x _y z : Nat) : Nat :=
  if block == Block.grass then
    if face == 0 then (if hash2 0x9e37 x z % 7 == 0 then tileGrassFlowers else tileGrassTop)
    else if face == 1 then tileDirt
    else tileGrassSide
  else if block == Block.dirt then tileDirt
  else if block == Block.stone then
    (if hash2 0x51de x z % 9 == 0 then tileMossStone else tileStone)
  else if block == Block.sand then tileSand
  else if block == Block.wood then
    (if face == 0 || face == 1 then tileWoodTop else tileWoodSide)
  else if block == Block.leaves then tileLeaves
  else if block == Block.marble then tileMarble
  else if block == Block.brick then tileBrick
  else if block == Block.glow then tileGlow
  else if block == Block.bedrock then tileBedrock
  else tileStone

/-- Atlas-space rectangle `(u0, v0, u1, v1)` for one tile, inset by a quarter
pixel so nearest-neighbour sampling never bleeds into a neighbouring tile. -/
def tileUvRect (tile : Nat) : Float32 × Float32 × Float32 × Float32 :=
  let col := tile % atlasCols
  let row := tile / atlasCols
  let inset : Float32 := 0.25
  let x0 := col.toFloat32 * 16 + inset
  let y0 := row.toFloat32 * 16 + inset
  let x1 := (col + 1).toFloat32 * 16 - inset
  let y1 := (row + 1).toFloat32 * 16 - inset
  (x0 / atlasWidth.toFloat32, y0 / atlasHeight.toFloat32,
    x1 / atlasWidth.toFloat32, y1 / atlasHeight.toFloat32)

/-- Normalised tile-space `(u, v)` of each face corner, in `faceGeometry` order. -/
def faceCornerUv (face : Nat) : Array (Float32 × Float32) :=
  match face with
  | 0 => #[(0, 0), (0, 1), (1, 1), (1, 0)]
  | 1 => #[(0, 0), (1, 0), (1, 1), (0, 1)]
  | 2 => #[(0, 1), (0, 0), (1, 0), (1, 1)]
  | 3 => #[(1, 1), (1, 0), (0, 0), (0, 1)]
  | 4 => #[(0, 1), (0, 0), (1, 0), (1, 1)]
  | _ => #[(0, 1), (0, 0), (1, 0), (1, 1)]

/-- Build the whole atlas as a raylib image by painting every tile pixel by
pixel in Lean. -/
def buildAtlasImage : Raylib.Image := Id.run do
  let mut img := Raylib.genImageColor (UInt32.ofNat atlasWidth) (UInt32.ofNat atlasHeight)
    (Raylib.Color.fromRgba 255 0 255 255)
  for tile in [0:atlasTileCount] do
    let col := tile % atlasCols
    let row := tile / atlasCols
    for y in [0:atlasTileSize] do
      for x in [0:atlasTileSize] do
        let c := tileColor tile x y
        img := Raylib.imageDrawPixel img (UInt32.ofNat (col * atlasTileSize + x))
          (UInt32.ofNat (row * atlasTileSize + y)) (Raylib.Color.fromRgba c.r c.g c.b c.a)
  return img

end Axiom
