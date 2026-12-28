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

def layoutSize : BaseIO (Int32 × Int32) := do
  let renderWidth ← Raylib.getRenderWidth
  let renderHeight ← Raylib.getRenderHeight
  let scale ← Raylib.getWindowScaleDPI
  let scaleX := if scale.x > 0 then scale.x else 1
  let scaleY := if scale.y > 0 then scale.y else 1
  return (max 1 (renderWidth.toFloat32 / scaleX).toInt32,
    max 1 (renderHeight.toFloat32 / scaleY).toInt32)

def createVisuals (ctx : Raylib.Context) : BaseIO Visuals := do
  return { material := Raylib.Material.getDefault ctx }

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

@[inline] def mixByte (a b : UInt8) (t : Float32) : UInt8 :=
  UInt8.ofNat (min 255 (a.toFloat32 + (b.toFloat32 - a.toFloat32) * t).toUInt32.toNat)

def mixRgba (a b : Rgba) (t : Float32) : Rgba :=
  ⟨mixByte a.r b.r t, mixByte a.g b.g t, mixByte a.b b.b t, mixByte a.a b.a t⟩

def daylight (time : Float32) : Float32 :=
  let angle := 0.85 + time * 0.0052359877 -- one full cycle every 20 minutes
  clamp32 0 1 (angle.sin * 1.18 + 0.12)

def drawSky (time : Float32) : BaseIO Unit := do
  let (width, height) ← layoutSize
  let light := daylight time
  let top := mixRgba ⟨15, 23, 48, 255⟩ ⟨77, 126, 166, 255⟩ light
  let bottom := mixRgba ⟨47, 49, 72, 255⟩ ⟨211, 192, 157, 255⟩ light
  Raylib.drawRectangleGradientV 0 0 width height
    (rgbaColor top) (rgbaColor bottom)
  let night := 1 - light
  if night > 0.05 then
    let starAlpha := UInt8.ofNat (min 220 (night * 230).toUInt32.toNat)
    for i in [0:38] do
      let x := Int32.ofNat ((hash2 0x57a2 i 9 % UInt64.ofNat width.toNatClampNeg).toNat)
      let starHeight := max 1 (height.toNatClampNeg * 2 / 3)
      let y := Int32.ofNat ((hash2 0x57a2 i 17 % UInt64.ofNat starHeight).toNat)
      let radius : Float32 := if i % 7 == 0 then 1.8 else 1.0
      Raylib.drawCircle x y radius (Raylib.Color.fromRgba 226 233 220 starAlpha)
  let angle := 0.85 + time * 0.0052359877
  let sunX := ((0.5 + angle.cos * 0.42) * width.toFloat32).toInt32
  let sunY := ((0.66 - angle.sin * 0.49) * height.toFloat32).toInt32
  let sunAlpha := UInt8.ofNat (min 245 (35 + light * 220).toUInt32.toNat)
  Raylib.drawCircle sunX sunY 72 (Raylib.Color.fromRgba 255 190 104 (sunAlpha / 8))
  Raylib.drawCircle sunX sunY 42 (Raylib.Color.fromRgba 255 222 156 (sunAlpha / 3))
  Raylib.drawCircle sunX sunY 18 (Raylib.Color.fromRgba 255 239 196 sunAlpha)

def drawWorldTint (time : Float32) : BaseIO Unit := do
  let darkness := 1 - daylight time
  if darkness > 0.02 then
    let (width, height) ← layoutSize
    let alpha := UInt8.ofNat (min 112 (darkness * 112).toUInt32.toNat)
    Raylib.drawRectangle 0 0 width height (Raylib.Color.fromRgba 13 20 42 alpha)

@[inline] def wrap32 (value span : Float32) : Float32 :=
  value - (value / span).floor * span

def drawClouds (time : Float32) : BaseIO Unit := do
  let white := Raylib.Color.fromRgba 245 240 225 185
  for i in [0:12] do
    let fi := i.toFloat32
    let x := wrap32 (fi * 17.3 + time * (0.38 + fi * 0.012)) 118 - 11
    let z := wrap32 (fi * 29.1 + 7) 112 - 8
    let y := 33 + (fi * 1.7).sin * 2.5
    Raylib.drawCubeV ⟨x, y, z⟩ ⟨8 + (i % 3).toFloat32 * 2.5, 0.65, 3.8⟩ white
    Raylib.drawCubeV ⟨x + 3.5, y + 0.35, z + 0.8⟩ ⟨5.5, 0.7, 3.1⟩ white

def drawOcean : BaseIO Unit := do
  let center : Vector3 := ⟨worldWidth.toFloat32 / 2, seaLevel.toFloat32 + 0.52, worldDepth.toFloat32 / 2⟩
  Raylib.drawPlane center ⟨108, 108⟩ (Raylib.Color.fromRgba 46 126 162 255)

def drawGlowHalos (time : Float32) : BaseIO Unit := do
  let pulse := 0.13 * (time * 2.2).sin + 0.58
  let color := Raylib.Color.fromRgba 255 184 72 (UInt8.ofNat (80 + (pulse * 70).toUInt32.toNat))
  for p in #[Vector3.mk 69.5 28.5 62.5, Vector3.mk 75.5 28.5 62.5, Vector3.mk 72.5 32.5 62.5] do
    Raylib.drawSphere p pulse color

def drawSelection (hit : Option VoxelHit) : BaseIO Unit := do
  if let some h := hit then
    let center : Vector3 := ⟨(Int32.ofInt h.x).toFloat32 + 0.5,
      (Int32.ofInt h.y).toFloat32 + 0.5, (Int32.ofInt h.z).toFloat32 + 0.5⟩
    Raylib.drawCubeWires center 1.014 1.014 1.014 (Raylib.Color.fromRgba 255 244 204 245)

def drawCrosshair : BaseIO Unit := do
  let (width, height) ← layoutSize
  let cx := width / 2
  let cy := height / 2
  let shadow := Raylib.Color.fromRgba 12 18 24 170
  let light := Raylib.Color.fromRgba 255 249 224 245
  Raylib.drawLine (cx - 8) (cy + 1) (cx + 8) (cy + 1) shadow
  Raylib.drawLine (cx + 1) (cy - 8) (cx + 1) (cy + 8) shadow
  Raylib.drawLine (cx - 7) cy (cx + 7) cy light
  Raylib.drawLine cx (cy - 7) cx (cy + 7) light

def drawHotbar (fonts : UiFonts) (player : Player) (lang : Lang) : BaseIO Unit := do
  let (width, height) ← layoutSize
  let slot : Int32 := 52
  let gap : Int32 := 5
  let total := slot * 9 + gap * 8
  let startX := (width - total) / 2
  let y := height - 78
  for i in [0:Block.palette.size] do
    let x := startX + Int32.ofNat i * (slot + gap)
    let selected := i == player.selected
    let panel := if selected then Raylib.Color.fromRgba 247 232 192 235 else Raylib.Color.fromRgba 20 28 35 190
    let border := if selected then Raylib.Color.fromRgba 255 244 210 255 else Raylib.Color.fromRgba 133 158 166 145
    let rect : Raylib.Rectangle := ⟨x.toFloat32, y.toFloat32, slot.toFloat32, slot.toFloat32⟩
    Raylib.drawRectangleRounded rect 0.18 5 panel
    Raylib.drawRectangleRoundedLinesEx rect 0.18 5 (if selected then 3 else 1) border
    let block := Block.palette[i]!
    let swatch : Raylib.Rectangle := ⟨(x + 12).toFloat32, (y + 12).toFloat32, 28, 28⟩
    Raylib.drawRectangleRounded swatch 0.16 4 (rgbaColor (Block.color block))
    drawUiText fonts s!"{i + 1}" (x + 5) (y + 4) 11 (Raylib.Color.fromRgba 255 255 255 175)
  let selectedBlock := Block.palette[player.selected]!
  let label := Block.name lang selectedBlock
  let textWidth ← measureUiText fonts label 18
  drawUiText fonts label ((width - textWidth) / 2) (y - 29) 18 (Raylib.Color.fromRgba 255 247 224 235)

def drawStatus (fonts : UiFonts) (player : Player) (showDebug : Bool) (lang : Lang) : BaseIO Unit := do
  let s := stringsOf lang
  Raylib.drawRectangleRounded ⟨18, 17, 192, 38⟩ 0.25 5 (Raylib.Color.fromRgba 16 25 32 185)
  drawUiText fonts "AXIOM  //  LEAN 4" 31 29 16 (Raylib.Color.fromRgba 246 232 193 245)
  if player.flying then
    Raylib.drawRectangleRounded ⟨18, 64, 112, 30⟩ 0.25 5 (Raylib.Color.fromRgba 170 111 55 205)
    drawUiText fonts s.flightMode 30 74 13 Raylib.Color.raywhite
  if showDebug then
    Raylib.drawRectangle 16 108 210 82 (Raylib.Color.fromRgba 10 15 20 190)
    let fps ← Raylib.getFPS
    drawUiText fonts s!"{fps} FPS" 26 118 13 Raylib.Color.raywhite
    drawUiText fonts s!"x {player.position.x}  y {player.position.y}" 26 145 13 Raylib.Color.raywhite
    drawUiText fonts s!"z {player.position.z}" 26 166 13 Raylib.Color.raywhite

def drawHud (fonts : UiFonts) (player : Player) (showDebug : Bool) (lang : Lang) : BaseIO Unit := do
  drawCrosshair
  drawHotbar fonts player lang
  drawStatus fonts player showDebug lang

def drawToast (fonts : UiFonts) (message : String) : BaseIO Unit := do
  let (width, _) ← layoutSize
  let textWidth ← measureUiText fonts message 16
  let x := (width - textWidth) / 2
  Raylib.drawRectangleRounded ⟨(x - 14).toFloat32, 112, (textWidth + 28).toFloat32, 34⟩ 0.3 5
    (Raylib.Color.fromRgba 18 27 33 218)
  drawUiText fonts message x 122 16 (Raylib.Color.fromRgba 255 240 207 245)

def drawTitleOverlay (fonts : UiFonts) (hasSave : Bool) (lang : Lang) : BaseIO Unit := do
  let (width, height) ← layoutSize
  let s := stringsOf lang
  Raylib.drawRectangleGradientH 0 0 (width * 3 / 5) height
    (Raylib.Color.fromRgba 10 18 25 235) (Raylib.Color.fromRgba 10 18 25 0)
  drawUiText fonts "AXIOM" 74 112 72 (Raylib.Color.fromRgba 255 240 203 255)
  drawUiText fonts s.titleSub 79 184 25 (Raylib.Color.fromRgba 235 176 104 255)
  drawUiText fonts s.tagline 80 229 19 (Raylib.Color.fromRgba 203 220 220 235)
  Raylib.drawRectangleRounded ⟨74, 300, 340, 64⟩ 0.16 6 (Raylib.Color.fromRgba 235 215 173 226)
  drawUiText fonts (if hasSave then s.continueGame else s.beginGame) 94 320 20 (Raylib.Color.fromRgba 24 35 40 255)
  drawUiText fonts s.langHint 434 322 15 (Raylib.Color.fromRgba 226 226 206 215)
  drawUiText fonts s.controlsMove 80 399 16 (Raylib.Color.fromRgba 238 238 220 220)
  drawUiText fonts s.controlsLook 80 426 16 (Raylib.Color.fromRgba 238 238 220 220)
  drawUiText fonts s.controlsAction 80 453 16 (Raylib.Color.fromRgba 238 238 220 220)
  drawUiText fonts s.footer 80 (height - 72) 14 (Raylib.Color.fromRgba 180 199 200 180)

def drawPauseOverlay (fonts : UiFonts) (lang : Lang) : BaseIO Unit := do
  let (width, height) ← layoutSize
  let s := stringsOf lang
  Raylib.drawRectangle 0 0 width height (Raylib.Color.fromRgba 7 12 17 178)
  let panelX := width / 2 - 230
  let panelY := height / 2 - 165
  Raylib.drawRectangleRounded ⟨panelX.toFloat32, panelY.toFloat32, 460, 330⟩ 0.08 8
    (Raylib.Color.fromRgba 22 31 38 244)
  drawUiText fonts s.pausedTitle (panelX + 54) (panelY + 47) 34 (Raylib.Color.fromRgba 255 236 197 255)
  drawUiText fonts s.resumeHint (panelX + 56) (panelY + 116) 18 (Raylib.Color.fromRgba 206 221 218 235)
  drawUiText fonts s.saveQuitHint (panelX + 56) (panelY + 151) 18 (Raylib.Color.fromRgba 206 221 218 235)
  drawUiText fonts s.respawnHint (panelX + 56) (panelY + 186) 18 (Raylib.Color.fromRgba 206 221 218 235)
  drawUiText fonts s.langPauseHint (panelX + 56) (panelY + 221) 18 (Raylib.Color.fromRgba 206 221 218 235)
  drawUiText fonts s.autosaveNote (panelX + 56) (panelY + 272) 14 (Raylib.Color.fromRgba 149 176 178 210)

end Axiom
