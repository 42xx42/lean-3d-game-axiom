import Axiom.Mesh
import Axiom.Physics
import Raylib

open Raymath
open Pod (Float32)

namespace Axiom

def rgbaColor (color : Rgba) : Raylib.Color :=
  Raylib.Color.fromRgba color.r color.g color.b color.a

structure Visuals where
  material : Raylib.Material
  atlas : Raylib.Texture

def layoutSize : BaseIO (Int32 × Int32) := do
  let renderWidth ← Raylib.getRenderWidth
  let renderHeight ← Raylib.getRenderHeight
  let scale ← Raylib.getWindowScaleDPI
  let scaleX := if scale.x > 0 then scale.x else 1
  let scaleY := if scale.y > 0 then scale.y else 1
  return (max 1 (renderWidth.toFloat32 / scaleX).toInt32,
    max 1 (renderHeight.toFloat32 / scaleY).toInt32)

/-- Upload the Lean-painted block atlas and bind it to the default mesh
material. Every block face samples one tile; vertex colours carry the light
and ambient-occlusion shading on top. -/
def createVisuals (ctx : Raylib.Context) : BaseIO Visuals := do
  let base := Raylib.Material.getDefault ctx
  let image := buildAtlasImage
  let atlas := Raylib.loadTextureFromImage ctx image
  Raylib.setTextureFilter (Raylib.Texture.ref atlas) Raylib.TextureFilter.point
  let diffuse : Raylib.MaterialMap := { texture := atlas }
  let material := { base with maps := base.maps.set Raylib.MaterialMapIndex.diffuse diffuse }
  return { material := material, atlas := atlas }

def Visuals.updateUniforms (_visuals : Visuals) (_cameraPosition : Vector3) (_time : Float32) : BaseIO Unit :=
  pure ()

/-! ## Localised UI text

Every player-facing string lives in `Strings`; `stringsOf lang` picks the table
for the active language. `Strings.entries` also feeds the glyph set rasterised
into the UI font, so any character that appears in a string is guaranteed to
have a glyph in the subset font shipped in `assets/ui-font.ttf`. -/

structure Strings where
  /-- Subtitle under the AXIOM wordmark on the title screen. -/
  titleSub : String
  tagline : String
  beginGame : String
  continueGame : String
  langHint : String
  controlsMove : String
  controlsLook : String
  controlsAction : String
  footer : String
  pausedTitle : String
  resumeHint : String
  saveQuitHint : String
  respawnHint : String
  langPauseHint : String
  autosaveNote : String
  flightMode : String
  loadingTitle : String
  loadingRecover : String
  loadingBuildHeadline : String
  loadingBuildDetail : String
  welcome : String
  picked : String
  mined : String
  placed : String
  returned : String
  saveFailed : String
  autosaveFailed : String
  cannotSave : String

def stringsZh : Strings := {
  titleSub := "FIRST LIGHT  ·  第一缕光"
  tagline := "完全用 Lean 4 编写的体素沙盒"
  beginGame := "点击 / 回车  开始"
  continueGame := "点击 / 回车  继续"
  langHint := "L  语言：中文 / EN"
  controlsMove := "WASD 移动   SPACE 跳跃   F 飞行"
  controlsLook := "鼠标 视角   SHIFT 疾跑   1-9 选方块"
  controlsAction := "左键 挖掘   右键 建造   ESC 暂停"
  footer := "每一个方块、碰撞与世界规则，都在 Lean 中运行。"
  pausedTitle := "世界已暂停"
  resumeHint := "点击 / ESC   返回岛屿"
  saveQuitHint := "Q     保存并返回标题"
  respawnHint := "R     在晨曦处重生"
  langPauseHint := "L     切换语言 / Switch language"
  autosaveNote := "你的世界会自动保存。"
  flightMode := "飞行模式"
  loadingTitle := "AXIOM: FIRST LIGHT"
  loadingRecover := "正在从证明中恢复岛屿……"
  loadingBuildHeadline := "正在构建地平线"
  loadingBuildDetail := "Lean 正在为每个可见面生成网格……"
  welcome := "欢迎来到第一缕光"
  picked := "已选取 "
  mined := "已挖掘 "
  placed := "已放置 "
  returned := "已回到最初的晨光"
  saveFailed := "保存失败 — 世界仍保持打开"
  autosaveFailed := "自动保存失败"
  cannotSave := "无法保存 — 留在当前世界"
}

def stringsEn : Strings := {
  titleSub := "FIRST LIGHT"
  tagline := "A voxel sandbox written entirely in Lean 4"
  beginGame := "CLICK / ENTER  BEGIN"
  continueGame := "CLICK / ENTER  CONTINUE"
  langHint := "L  Language: EN / 中文"
  controlsMove := "WASD move   SPACE jump   F fly"
  controlsLook := "MOUSE look   SHIFT sprint   1-9 blocks"
  controlsAction := "LEFT mine   RIGHT build   ESC pause"
  footer := "Every block, collision and world rule runs in Lean."
  pausedTitle := "WORLD PAUSED"
  resumeHint := "CLICK / ESC   return to the island"
  saveQuitHint := "Q     save and return to title"
  respawnHint := "R     respawn at first light"
  langPauseHint := "L     switch language"
  autosaveNote := "Your world is saved automatically."
  flightMode := "FLIGHT MODE"
  loadingTitle := "AXIOM: FIRST LIGHT"
  loadingRecover := "Recovering the island from a proof..."
  loadingBuildHeadline := "BUILDING THE HORIZON"
  loadingBuildDetail := "Lean is meshing every visible face..."
  welcome := "Welcome to First Light"
  picked := "Picked "
  mined := "Mined "
  placed := "Placed "
  returned := "Returned to first light"
  saveFailed := "Save failed — world remains open"
  autosaveFailed := "Autosave failed"
  cannotSave := "Could not save — staying in world"
}

def stringsOf : Lang → Strings
  | .zh => stringsZh
  | .en => stringsEn

def Strings.entries (s : Strings) : List String :=
  [s.titleSub, s.tagline, s.beginGame, s.continueGame, s.langHint,
   s.controlsMove, s.controlsLook, s.controlsAction, s.footer,
   s.pausedTitle, s.resumeHint, s.saveQuitHint, s.respawnHint, s.langPauseHint, s.autosaveNote,
   s.flightMode, s.loadingTitle, s.loadingRecover, s.loadingBuildHeadline, s.loadingBuildDetail,
   s.welcome, s.picked, s.mined, s.placed, s.returned,
   s.saveFailed, s.autosaveFailed, s.cannotSave]

/-- Strings drawn at 24 px or larger: rasterised at a bigger base size so the
hero title, the pause heading and the loading headline stay crisp. -/
def Strings.displayEntries (s : Strings) : List String :=
  ["AXIOM", s.titleSub, s.pausedTitle, s.loadingTitle, s.loadingBuildHeadline]

def collectGlyphs (texts : List String) : Array Char :=
  texts.foldl (fun acc text =>
    text.toList.foldl (fun acc c => if acc.contains c then acc else acc.push c) acc) #[]

/-- Block names are drawn above the hotbar and in toasts; they live in
`Axiom.World`, so they are added to the glyph set separately. -/
def blockNameTexts : List String :=
  (Block.palette.toList ++ [Block.bedrock, Block.air]).flatMap fun block =>
    [Block.nameEn block, Block.nameZh block]

def uiBodyChars : Array Char :=
  let ascii := (List.range 95).map (fun i => String.mk [Char.ofNat (32 + i)])
  collectGlyphs (ascii ++ stringsZh.entries ++ stringsEn.entries ++ blockNameTexts)

def uiDisplayChars : Array Char :=
  collectGlyphs (stringsZh.displayEntries ++ stringsEn.displayEntries)

/-! ## UI font

raylib's built-in font is ASCII-only, so the UI loads `assets/ui-font.ttf` (a
subset of Noto Sans SC SemiBold that covers every glyph in `Strings`). On the
web build the file is embedded into the virtual filesystem at the same path;
on native builds it ships next to the executable. If the font is missing the
helpers below fall back to raylib's default font. -/

structure UiFonts where
  body : Option Raylib.Font := none
  display : Option Raylib.Font := none

def uiFontPaths : BaseIO (List String) := do
  let appDir := toString (← Raylib.getApplicationDirectory)
  let sep := if appDir.endsWith "/" then "" else "/"
  return [appDir ++ sep ++ "assets/ui-font.ttf", "assets/ui-font.ttf", "/assets/ui-font.ttf"]

def loadUiFonts (ctx : Raylib.Context) : BaseIO UiFonts := do
  let mut found : Option String := none
  for path in (← uiFontPaths) do
    if found.isNone then
      if ← Raylib.fileExists (System.FilePath.mk path) then
        found := some path
  if let some path := found then
    let file := System.FilePath.mk path
    let body ← Raylib.loadFontEx ctx file 22 (some uiBodyChars)
    let display ← Raylib.loadFontEx ctx file 64 (some uiDisplayChars)
    return {
      body := if Raylib.isFontValid body then some body else none
      display := if Raylib.isFontValid display then some display else none
    }
  return {}

def pickUiFont (fonts : UiFonts) (size : Int32) : Option Raylib.Font :=
  if size ≥ 24 then
    match fonts.display with
    | some font => some font
    | none => fonts.body
  else
    fonts.body

@[inline] def uiSpacing (size : Int32) : Float32 :=
  if size ≥ 24 then 1.0 else 0.4

def drawUiText (fonts : UiFonts) (text : String) (x y : Int32) (size : Int32) (color : Raylib.Color) : BaseIO Unit := do
  match pickUiFont fonts size with
  | some font =>
    Raylib.drawTextEx font text ⟨x.toFloat32, y.toFloat32⟩ size.toFloat32 (uiSpacing size) color
  | none =>
    Raylib.drawText text x y size color

def measureUiText (fonts : UiFonts) (text : String) (size : Int32) : BaseIO Int32 := do
  match pickUiFont fonts size with
  | some font =>
    let dims := Raylib.measureTextEx font text size.toFloat32 (uiSpacing size)
    return dims.x.toInt32
  | none =>
    return (← Raylib.measureText text (UInt32.ofNat size.toNat)).toInt32

/-! ## Sky, sun, moon and clouds -/

def sunAngle (time : Float32) : Float32 :=
  0.85 + time * 0.0052359877 -- one full cycle every 20 minutes

def daylight (time : Float32) : Float32 :=
  clamp32 0 1 ((sunAngle time).sin * 1.18 + 0.12)

def drawStars (width horizon : Int32) (night time : Float32) : BaseIO Unit := do
  if night > 0.04 then
    let count := 96
    for i in [0:count] do
      let fx := (hash2 0x57a2 i 9 % UInt64.ofNat (max 1 width.toNat)).toNat
      let fy := (hash2 0x57a2 i 17 % UInt64.ofNat (max 1 horizon.toNat)).toNat
      let twinkle := 0.55 + 0.45 * ((time * (0.9 + (i % 5).toFloat32 * 0.37) + i.toFloat32 * 1.7).sin)
      let baseAlpha := night * (0.55 + (hash2 0x57a2 i 23 % 45).toNat.toFloat32 / 100)
      let alpha := UInt8.ofNat (min 235 ((baseAlpha * twinkle * 255).toUInt32.toNat))
      let big := i % 9 == 0
      let radius : Float32 := if big then 2.0 else if i % 4 == 0 then 1.4 else 0.9
      let warm := i % 6 == 0
      let color :=
        if warm then Raylib.Color.fromRgba 255 226 186 alpha
        else Raylib.Color.fromRgba 222 232 244 alpha
      Raylib.drawCircle (Int32.ofNat fx) (Int32.ofNat fy) radius color
      if big then
        Raylib.drawCircle (Int32.ofNat fx) (Int32.ofNat fy) 4.5
          (Raylib.Color.fromRgba 200 220 255 (UInt8.ofNat (alpha.toNat / 5)))

def drawSun (width height : Int32) (time light : Float32) : BaseIO Unit := do
  let angle := sunAngle time
  let sunX := ((0.5 + angle.cos * 0.42) * width.toFloat32).toInt32
  let sunY := ((0.66 - angle.sin * 0.49) * height.toFloat32).toInt32
  let dusk := clamp32 0 1 (1 - (angle.sin * 2.2).abs)
  let coreR := 255
  let coreG := UInt8.ofNat (239 - (dusk * 30).toUInt32.toNat)
  let coreB := UInt8.ofNat (196 - (dusk * 70).toUInt32.toNat)
  let coreA := UInt8.ofNat (min 250 (40 + light * 215).toUInt32.toNat)
  Raylib.drawCircle sunX sunY 110 (Raylib.Color.fromRgba 255 176 92 (UInt8.ofNat (min 255 (10 + dusk * 22).toUInt32.toNat)))
  Raylib.drawCircle sunX sunY 74 (Raylib.Color.fromRgba 255 190 104 (UInt8.ofNat (min 255 (16 + light * 28).toUInt32.toNat)))
  Raylib.drawCircle sunX sunY 44 (Raylib.Color.fromRgba 255 220 150 (UInt8.ofNat (min 255 (26 + light * 56).toUInt32.toNat)))
  Raylib.drawCircle sunX sunY 20 (Raylib.Color.fromRgba coreR coreG coreB coreA)

def drawMoon (width height : Int32) (night : Float32) : BaseIO Unit := do
  if night > 0.12 then
    let angle := sunAngle 0 + 3.14159265
    let moonX := ((0.5 + angle.cos * 0.40) * width.toFloat32).toInt32
    let moonY := ((0.66 - angle.sin * 0.44) * height.toFloat32).toInt32
    let alpha := UInt8.ofNat (min 235 (night * 240).toUInt32.toNat)
    Raylib.drawCircle moonX moonY 52 (Raylib.Color.fromRgba 190 208 236 (UInt8.ofNat (alpha.toNat / 8)))
    Raylib.drawCircle moonX moonY 26 (Raylib.Color.fromRgba 208 222 240 (UInt8.ofNat (alpha.toNat / 4)))
    Raylib.drawCircle moonX moonY 15 (Raylib.Color.fromRgba 238 242 246 alpha)
    Raylib.drawCircle (moonX - 4) (moonY - 3) 3 (Raylib.Color.fromRgba 206 214 226 (UInt8.ofNat (alpha.toNat * 3 / 4)))
    Raylib.drawCircle (moonX + 5) (moonY + 4) 2 (Raylib.Color.fromRgba 206 214 226 (UInt8.ofNat (alpha.toNat * 3 / 4)))
    Raylib.drawCircle (moonX + 3) (moonY - 6) 1 (Raylib.Color.fromRgba 214 222 232 alpha)

def drawSky (time : Float32) : BaseIO Unit := do
  let (width, height) ← layoutSize
  let light := daylight time
  let angle := sunAngle time
  let dusk := clamp32 0 1 (1 - (angle.sin * 2.2).abs)
  let top := mixRgba ⟨8, 15, 38, 255⟩ ⟨54, 114, 172, 255⟩ light
  let mid := mixRgba ⟨28, 36, 68, 255⟩ ⟨124, 174, 208, 255⟩ light
  let lowBase := mixRgba ⟨50, 46, 72, 255⟩ ⟨232, 204, 162, 255⟩ light
  let low := mixRgba lowBase ⟨246, 148, 90, 255⟩ (dusk * 0.78)
  let horizonY := height * 58 / 100
  Raylib.drawRectangleGradientV 0 0 width horizonY (rgbaColor top) (rgbaColor mid)
  Raylib.drawRectangleGradientV 0 horizonY width (max 1 (height - horizonY)) (rgbaColor mid) (rgbaColor low)
  drawStars width horizonY (1 - light) time
  drawMoon width height (1 - light)
  drawSun width height time light

def drawWorldTint (time : Float32) : BaseIO Unit := do
  let darkness := 1 - daylight time
  if darkness > 0.02 then
    let (width, height) ← layoutSize
    let alpha := UInt8.ofNat (min 118 (darkness * 118).toUInt32.toNat)
    Raylib.drawRectangle 0 0 width height (Raylib.Color.fromRgba 12 19 44 alpha)

def drawVignette : BaseIO Unit := do
  let (width, height) ← layoutSize
  let clear := Raylib.Color.fromRgba 5 9 15 0
  Raylib.drawRectangleGradientV 0 0 width 110 (Raylib.Color.fromRgba 5 9 15 84) clear
  Raylib.drawRectangleGradientV 0 (height - 150) width 150 clear (Raylib.Color.fromRgba 5 9 15 118)
  Raylib.drawRectangleGradientH 0 0 130 height (Raylib.Color.fromRgba 5 9 15 58) clear
  Raylib.drawRectangleGradientH (width - 130) 0 130 height clear (Raylib.Color.fromRgba 5 9 15 58)

@[inline] def wrap32 (value span : Float32) : Float32 :=
  value - (value / span).floor * span

def drawCloudPuff (cx cy cz sx sy sz : Float32) (lit shade : Raylib.Color) : BaseIO Unit := do
  Raylib.drawCubeV ⟨cx, cy - sy * 0.26, cz⟩ ⟨sx, sy * 0.5, sz⟩ shade
  Raylib.drawCubeV ⟨cx, cy + sy * 0.24, cz⟩ ⟨sx * 0.9, sy * 0.62, sz * 0.9⟩ lit

def drawClouds (time : Float32) : BaseIO Unit := do
  let light := daylight time
  let angle := sunAngle time
  let dusk := clamp32 0 1 (1 - (angle.sin * 2.2).abs)
  let litRgba := mixRgba (mixRgba ⟨96, 110, 150, 150⟩ ⟨255, 247, 230, 195⟩ light) ⟨255, 198, 150, 195⟩ (dusk * 0.6)
  let shadeRgba := mixRgba (mixRgba ⟨52, 62, 96, 135⟩ ⟨200, 196, 190, 170⟩ light) ⟨190, 130, 110, 170⟩ (dusk * 0.5)
  let lit := rgbaColor litRgba
  let shade := rgbaColor shadeRgba
  for i in [0:10] do
    let fi := i.toFloat32
    let speed := 0.34 + (i % 3).toFloat32 * 0.11
    let x := wrap32 (fi * 23.7 + time * speed) 152 - 28
    let z := wrap32 (fi * 31.3 + 11) 132 - 18
    let y := 34 + (fi * 1.3).sin * 2.2
    let size := 7.2 + (i % 4).toFloat32 * 1.9
    drawCloudPuff x y z size 1.0 (size * 0.55) lit shade
    drawCloudPuff (x + size * 0.55) (y + 0.28) (z + 0.5) (size * 0.62) 0.9 (size * 0.42) lit shade
    drawCloudPuff (x - size * 0.52) (y - 0.06) (z - 0.4) (size * 0.55) 0.8 (size * 0.4) lit shade

def drawOcean (time : Float32) : BaseIO Unit := do
  let center : Vector3 := ⟨worldWidth.toFloat32 / 2, seaLevel.toFloat32 + 0.52, worldDepth.toFloat32 / 2⟩
  let light := daylight time
  let deep := mixRgba ⟨22, 54, 96, 255⟩ ⟨44, 122, 164, 255⟩ light
  let shimmer := mixRgba ⟨40, 70, 110, 26⟩ ⟨140, 210, 228, 30⟩ light
  Raylib.drawPlane center ⟨148, 148⟩ (rgbaColor deep)
  let drift := (time * 0.12).sin * 0.02
  Raylib.drawPlane ⟨center.x + drift, seaLevel.toFloat32 + 0.535, center.z - drift⟩ ⟨148, 148⟩ (rgbaColor shimmer)

def drawGlowHalos (time : Float32) : BaseIO Unit := do
  let pulse := 0.13 * (time * 2.2).sin + 0.58
  let color := Raylib.Color.fromRgba 255 184 72 (UInt8.ofNat (80 + (pulse * 70).toUInt32.toNat))
  let soft := Raylib.Color.fromRgba 255 206 120 (UInt8.ofNat (26 + (pulse * 26).toUInt32.toNat))
  for p in #[Vector3.mk 69.5 28.5 62.5, Vector3.mk 75.5 28.5 62.5, Vector3.mk 72.5 32.5 62.5] do
    Raylib.drawSphere p (pulse * 2.1) soft
    Raylib.drawSphere p pulse color

def drawSelection (hit : Option VoxelHit) : BaseIO Unit := do
  if let some h := hit then
    let center : Vector3 := ⟨(Int32.ofInt h.x).toFloat32 + 0.5,
      (Int32.ofInt h.y).toFloat32 + 0.5, (Int32.ofInt h.z).toFloat32 + 0.5⟩
    Raylib.drawCubeWires center 1.03 1.03 1.03 (Raylib.Color.fromRgba 20 26 30 150)
    Raylib.drawCubeWires center 1.016 1.016 1.016 (Raylib.Color.fromRgba 255 244 204 245)

/-! ## HUD -/

def drawCrosshair : BaseIO Unit := do
  let (width, height) ← layoutSize
  let cx := width / 2
  let cy := height / 2
  let shadow := Raylib.Color.fromRgba 12 18 24 170
  let light := Raylib.Color.fromRgba 255 249 224 245
  Raylib.drawCircle cx cy 2 shadow
  Raylib.drawCircle cx cy 1 light
  Raylib.drawLine (cx - 10) (cy + 1) (cx - 4) (cy + 1) shadow
  Raylib.drawLine (cx + 4) (cy + 1) (cx + 10) (cy + 1) shadow
  Raylib.drawLine (cx + 1) (cy - 10) (cx + 1) (cy - 4) shadow
  Raylib.drawLine (cx + 1) (cy + 4) (cx + 1) (cy + 10) shadow
  Raylib.drawLine (cx - 9) cy (cx - 5) cy light
  Raylib.drawLine (cx + 5) cy (cx + 9) cy light
  Raylib.drawLine cx (cy - 9) cx (cy - 5) light
  Raylib.drawLine cx (cy + 5) cx (cy + 9) light

def drawHotbar (fonts : UiFonts) (player : Player) (lang : Lang) : BaseIO Unit := do
  let (width, height) ← layoutSize
  let slot : Int32 := 54
  let gap : Int32 := 6
  let total := slot * 9 + gap * 8
  let startX := (width - total) / 2
  let y := height - 84
  Raylib.drawRectangleRounded ⟨(startX - 12).toFloat32, (y - 10).toFloat32,
    (total + 24).toFloat32, (slot + 20).toFloat32⟩ 0.22 6 (Raylib.Color.fromRgba 10 16 22 120)
  for i in [0:Block.palette.size] do
    let x := startX + Int32.ofNat i * (slot + gap)
    let selected := i == player.selected
    let rect : Raylib.Rectangle := ⟨x.toFloat32, y.toFloat32, slot.toFloat32, slot.toFloat32⟩
    if selected then
      Raylib.drawRectangleRounded ⟨(x - 3).toFloat32, (y - 3).toFloat32, (slot + 6).toFloat32, (slot + 6).toFloat32⟩
        0.2 6 (Raylib.Color.fromRgba 255 214 130 70)
    let panel := if selected then Raylib.Color.fromRgba 250 236 200 242 else Raylib.Color.fromRgba 20 28 36 198
    let border := if selected then Raylib.Color.fromRgba 255 248 220 255 else Raylib.Color.fromRgba 126 152 162 140
    Raylib.drawRectangleRounded rect 0.18 6 panel
    Raylib.drawRectangleRoundedLinesEx rect 0.18 6 (if selected then 2 else 1) border
    let block := Block.palette[i]!
    let base := Block.color block
    let sx := (x + 13).toFloat32
    let sy := (y + 15).toFloat32
    let swatch : Raylib.Rectangle := ⟨sx, sy, 28, 28⟩
    Raylib.drawRectangleRounded swatch 0.14 4 (rgbaColor base)
    -- small facet highlight and shadow to hint at the block's texture
    Raylib.drawRectangle (x + 16) (y + 18) 10 10 (rgbaColor (mixRgba base ⟨255, 255, 255, 255⟩ 0.28))
    Raylib.drawRectangle (x + 28) (y + 30) 10 10 (rgbaColor (mixRgba base ⟨0, 0, 0, 255⟩ 0.26))
    if selected then
      Raylib.drawRectangleRoundedLinesEx ⟨sx, sy, 28, 28⟩ 0.14 4 1 (Raylib.Color.fromRgba 255 255 255 120)
    drawUiText fonts s!"{i + 1}" (x + 6) (y + 4) 11
      (if selected then Raylib.Color.fromRgba 60 48 28 230 else Raylib.Color.fromRgba 255 255 255 170)
  let selectedBlock := Block.palette[player.selected]!
  let label := Block.name lang selectedBlock
  let textWidth ← measureUiText fonts label 18
  Raylib.drawRectangleRounded ⟨((width - textWidth) / 2 - 14).toFloat32, (y - 38).toFloat32,
    (textWidth + 28).toFloat32, 28⟩ 0.4 5 (Raylib.Color.fromRgba 12 19 26 150)
  drawUiText fonts label ((width - textWidth) / 2) (y - 33) 18 (Raylib.Color.fromRgba 255 246 222 242)

def drawStatus (fonts : UiFonts) (player : Player) (showDebug : Bool) (lang : Lang) : BaseIO Unit := do
  let s := stringsOf lang
  Raylib.drawRectangleRounded ⟨18, 17, 196, 38⟩ 0.25 6 (Raylib.Color.fromRgba 14 22 30 186)
  Raylib.drawRectangleRoundedLinesEx ⟨18, 17, 196, 38⟩ 0.25 6 1 (Raylib.Color.fromRgba 214 176 112 110)
  Raylib.drawCircle 34 36 4 (Raylib.Color.fromRgba 255 198 96 240)
  drawUiText fonts "AXIOM  //  LEAN 4" 46 29 16 (Raylib.Color.fromRgba 246 232 193 245)
  if player.flying then
    Raylib.drawRectangleRounded ⟨18, 64, 118, 30⟩ 0.25 5 (Raylib.Color.fromRgba 170 111 55 210)
    drawUiText fonts s.flightMode 30 74 13 Raylib.Color.raywhite
  if showDebug then
    Raylib.drawRectangleRounded ⟨16, 104, 216, 92⟩ 0.12 5 (Raylib.Color.fromRgba 10 15 20 190)
    let fps ← Raylib.getFPS
    drawUiText fonts s!"{fps} FPS" 26 114 13 Raylib.Color.raywhite
    drawUiText fonts s!"x {player.position.x}  y {player.position.y}" 26 141 13 Raylib.Color.raywhite
    drawUiText fonts s!"z {player.position.z}" 26 164 13 Raylib.Color.raywhite

def drawHud (fonts : UiFonts) (player : Player) (showDebug : Bool) (lang : Lang) : BaseIO Unit := do
  drawCrosshair
  drawHotbar fonts player lang
  drawStatus fonts player showDebug lang

def drawToast (fonts : UiFonts) (message : String) : BaseIO Unit := do
  let (width, _) ← layoutSize
  let textWidth ← measureUiText fonts message 16
  let x := (width - textWidth) / 2
  Raylib.drawRectangleRounded ⟨(x - 18).toFloat32, 110, (textWidth + 36).toFloat32, 36⟩ 0.32 6
    (Raylib.Color.fromRgba 16 25 32 222)
  Raylib.drawRectangleRoundedLinesEx ⟨(x - 18).toFloat32, 110, (textWidth + 36).toFloat32, 36⟩ 0.32 6 1
    (Raylib.Color.fromRgba 232 190 118 150)
  Raylib.drawRectangle (x - 18) 118 3 20 (Raylib.Color.fromRgba 255 206 120 240)
  drawUiText fonts message x 121 16 (Raylib.Color.fromRgba 255 240 207 245)

def drawTitleOverlay (fonts : UiFonts) (hasSave : Bool) (lang : Lang) : BaseIO Unit := do
  let (width, height) ← layoutSize
  let s := stringsOf lang
  Raylib.drawRectangleGradientH 0 0 (width * 3 / 5) height
    (Raylib.Color.fromRgba 8 15 22 238) (Raylib.Color.fromRgba 8 15 22 0)
  Raylib.drawRectangleGradientV 0 (height - 120) width 120
    (Raylib.Color.fromRgba 8 15 22 0) (Raylib.Color.fromRgba 8 15 22 150)
  -- gold rule above the wordmark
  Raylib.drawRectangle 78 96 64 3 (Raylib.Color.fromRgba 236 178 106 255)
  drawUiText fonts "AXIOM" 74 108 74 (Raylib.Color.fromRgba 255 241 206 255)
  drawUiText fonts "AXIOM" 77 111 74 (Raylib.Color.fromRgba 255 190 104 28)
  drawUiText fonts s.titleSub 80 188 25 (Raylib.Color.fromRgba 238 180 108 255)
  drawUiText fonts s.tagline 81 231 19 (Raylib.Color.fromRgba 203 220 220 235)
  let button : Raylib.Rectangle := ⟨74, 300, 344, 64⟩
  Raylib.drawRectangleRounded ⟨72, 296, 348, 72⟩ 0.18 8 (Raylib.Color.fromRgba 255 206 120 36)
  Raylib.drawRectangleRounded button 0.16 8 (Raylib.Color.fromRgba 238 218 176 232)
  Raylib.drawRectangleRoundedLinesEx button 0.16 8 2 (Raylib.Color.fromRgba 255 246 214 255)
  Raylib.drawCircle 102 332 5 (Raylib.Color.fromRgba 214 140 72 240)
  drawUiText fonts (if hasSave then s.continueGame else s.beginGame) 116 320 20 (Raylib.Color.fromRgba 26 36 42 255)
  Raylib.drawRectangleRounded ⟨436, 316, 186, 32⟩ 0.4 5 (Raylib.Color.fromRgba 14 22 30 130)
  drawUiText fonts s.langHint 448 322 15 (Raylib.Color.fromRgba 230 228 208 225)
  Raylib.drawRectangle 80 386 320 1 (Raylib.Color.fromRgba 210 196 160 70)
  drawUiText fonts s.controlsMove 80 399 16 (Raylib.Color.fromRgba 238 238 220 225)
  -- TEMP DEBUG (mapp branch): inspect the broken zh controls line
  drawUiText fonts s!"mvLen={s.controlsMove.length} mvBytes={s.controlsMove.utf8ByteSize} lkLen={s.controlsLook.length}" 80 484 14 (Raylib.Color.fromRgba 255 120 120 255)
  let bodySize := uiBodyChars.size
  let tailCodes := (List.range 8).map fun k =>
    let idx := bodySize - 8 + k
    if idx < bodySize then toString (uiBodyChars[idx]!).toNat else "-"
  let tailStr := String.intercalate "," tailCodes
  drawUiText fonts s!"body={bodySize} disp={uiDisplayChars.size} tail={tailStr}" 80 502 14 (Raylib.Color.fromRgba 255 120 120 255)
  -- TEMP DEBUG: draw the same string with raylib's built-in ASCII font
  Raylib.drawText s.controlsMove 80 520 16 (Raylib.Color.fromRgba 255 255 255 255)
  let probes : List Char := ['移', '动', '跳', '跃', '飞', '行', '草', '地']
  let probeStr := String.intercalate "," (probes.map fun c => if uiBodyChars.contains c then "1" else "0")
  drawUiText fonts s!"has={probeStr}" 80 542 14 (Raylib.Color.fromRgba 255 120 120 255)
  let codes := s.controlsMove.toList.map fun c => toString c.toNat
  let codeStr1 := String.intercalate "," (codes.take 12)
  let codeStr2 := String.intercalate "," (codes.drop 12)
  drawUiText fonts s!"a={codeStr1}" 80 562 12 (Raylib.Color.fromRgba 255 170 120 255)
  drawUiText fonts s!"b={codeStr2}" 80 580 12 (Raylib.Color.fromRgba 255 170 120 255)
  drawUiText fonts s.controlsLook 80 426 16 (Raylib.Color.fromRgba 238 238 220 225)
  drawUiText fonts s.controlsAction 80 453 16 (Raylib.Color.fromRgba 238 238 220 225)
  drawUiText fonts s.footer 80 (height - 72) 14 (Raylib.Color.fromRgba 180 199 200 190)

def drawPauseOverlay (fonts : UiFonts) (lang : Lang) : BaseIO Unit := do
  let (width, height) ← layoutSize
  let s := stringsOf lang
  Raylib.drawRectangle 0 0 width height (Raylib.Color.fromRgba 7 12 17 180)
  let panelX := width / 2 - 230
  let panelY := height / 2 - 165
  let panel : Raylib.Rectangle := ⟨panelX.toFloat32, panelY.toFloat32, 460, 330⟩
  Raylib.drawRectangleRounded panel 0.08 8 (Raylib.Color.fromRgba 20 29 37 246)
  Raylib.drawRectangleRoundedLinesEx panel 0.08 8 1 (Raylib.Color.fromRgba 226 184 116 120)
  Raylib.drawRectangle (panelX + 54) (panelY + 96) 56 3 (Raylib.Color.fromRgba 236 178 106 255)
  drawUiText fonts s.pausedTitle (panelX + 54) (panelY + 42) 34 (Raylib.Color.fromRgba 255 236 197 255)
  drawUiText fonts s.resumeHint (panelX + 56) (panelY + 118) 18 (Raylib.Color.fromRgba 208 222 220 238)
  drawUiText fonts s.saveQuitHint (panelX + 56) (panelY + 153) 18 (Raylib.Color.fromRgba 208 222 220 238)
  drawUiText fonts s.respawnHint (panelX + 56) (panelY + 188) 18 (Raylib.Color.fromRgba 208 222 220 238)
  drawUiText fonts s.langPauseHint (panelX + 56) (panelY + 223) 18 (Raylib.Color.fromRgba 208 222 220 238)
  drawUiText fonts s.autosaveNote (panelX + 56) (panelY + 276) 14 (Raylib.Color.fromRgba 149 176 178 215)

end Axiom
