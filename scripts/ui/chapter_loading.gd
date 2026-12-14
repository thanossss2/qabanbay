extends Control
## Chapter loading card in the menu's pixel style: the chapter painting on
## the 640×360 grid, a felt plaque with the title, a segmented progress strip.

const UI := preload("res://scripts/ui/pixel_ui.gd")
const Settings := preload("res://scripts/settings.gd")
const ART_PATH := "res://art/animation/chapter-covers.png"
const PLACES_KK := ["ЗАЙСАН / КӨЛ ЖАҒАСЫ", "АЯГӨЗ / АТТЫ ҚАРАУЫЛ", "АЯГӨЗ / ЖЕКПЕ-ЖЕК", "АЯГӨЗ / ЖАЯУ САП", "ШАТҚАЛ / АРТҚЫ ҚОРҒАН"]
const PLACES_RU := ["ЗАЙСАН / БЕРЕГ ОЗЕРА", "АЯГОЗ / КОННЫЙ ДОЗОР", "АЯГОЗ / ПОЕДИНОК", "АЯГОЗ / ПЕШИЙ СТРОЙ", "УЩЕЛЬЕ / АРЬЕРГАРД"]
const CELLS := 40

var chapter_title := ""
var chapter_index := 0
var tip := ""
var ratio := 0.0
var clock := 0.0
var _art: Texture2D

func _ready() -> void:
 texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 var sheet: Texture2D = load(ART_PATH)
 var cell := sheet.get_size() / Vector2(3, 2)
 var extent := Vector2(cell.x, minf(cell.y, cell.x * 360.0 / 640.0))
 var origin := Vector2(chapter_index % 3, floori(chapter_index / 3.0)) * cell + (cell - extent) * 0.5
 _art = UI.pixelate(ART_PATH, Rect2(origin, extent), Vector2i(640, 360))

func _process(delta: float) -> void:
 clock += delta
 queue_redraw()

func _draw() -> void:
 var viewport := get_viewport_rect().size
 draw_rect(Rect2(Vector2.ZERO, viewport), UI.INK)
 var k := minf(viewport.x / 1280.0, viewport.y / 720.0)
 draw_set_transform((viewport - Vector2(1280, 720) * k) * 0.5, 0.0, Vector2.ONE * k * 2.0)
 var c := self
 # Painting, with a slow one-pixel-step drift so the card feels alive.
 var drift := roundf(minf(clock, 4.0) * 1.5)
 c.draw_texture_rect(_art, Rect2(-6 + drift, 0, 652, 360), false)
 # Stepped dusk over the lower half, in 4-px bands like the menu sky.
 for row in range(24):
  var a := smoothstep(0.0, 1.0, row / 23.0) * 0.82
  c.draw_rect(Rect2(0, 168 + row * 8, 640, 8), Color(UI.INK, a))
 _top(c)
 _plaque(c, Rect2(24, 232, 592, 108))
 draw_set_transform(Vector2.ZERO)

## Small ram-horn crest and game name at the top, like the menu header.
func _top(c: CanvasItem) -> void:
 c.draw_rect(Rect2(0, 0, 640, 24), Color(UI.INK, 0.55))
 UI.horn(c, Vector2(26, 12), UI.GOLD, 1, UI.INK)
 UI.text(c, Vector2(42, 16), "ҚАБАНБАЙ", 8, UI.GOLD)
 var label := Settings.tr2("ЖҮКТЕЛУДЕ", "ЗАГРУЗКА")
 var dots := ".".repeat(int(clock * 2.5) % 4)
 UI.text(c, Vector2(598, 16), label, 8, UI.MUTED, 2)
 UI.text(c, Vector2(600, 16), dots, 8, UI.MUTED)

func _plaque(c: CanvasItem, r: Rect2) -> void:
 UI.plaque(c, r, UI.FELT, UI.WOOL)
 var x := r.position.x + 16
 var kk := Settings.kazakh()
 var numeral: String = ["I", "II", "III", "IV", "V"][chapter_index]
 var heading := ("%s ТАРАУ" % numeral) if kk else ("ГЛАВА " + numeral)
 var place: String = (PLACES_KK if kk else PLACES_RU)[chapter_index]
 var y := r.position.y + 20
 UI.text(c, Vector2(x, y), heading, 8, UI.GOLD)
 var dx := x + UI.width(heading) + 8
 _diamond(c, Vector2(dx + 2, y - 4), UI.GOLD)
 UI.text(c, Vector2(dx + 12, y), place, 8, UI.MUTED)
 # Title: 24 px when it fits, else 16.
 var size := 24 if UI.width(chapter_title, 24) <= r.size.x - 32 else 16
 UI.outlined(c, Vector2(x, y + 12 + size), chapter_title, size, UI.WOOL, UI.INK, Color(0, 0, 0, 0), 0)
 _strip(c, Vector2(x, r.position.y + 70))
 UI.wrapped(c, Vector2(x, r.position.y + 98), tip, r.size.x - 32, 8, Color(UI.WOOL, 0.9))

## Segmented progress strip; on web the load has no progress, so a bright
## run of cells travels back and forth instead.
func _strip(c: CanvasItem, at: Vector2) -> void:
 var lit_from := 0
 var lit_to := 0
 if ratio < 0.0:
  var run := 6
  var t := sin(clock * 2.4) * 0.5 + 0.5
  lit_from = int(roundf(t * (CELLS - run)))
  lit_to = lit_from + run
 else:
  lit_to = int(roundf(clampf(ratio, 0.0, 1.0) * CELLS))
 for i in range(CELLS):
  var cell := Rect2(at + Vector2(i * 14, 0), Vector2(10, 6))
  c.draw_rect(cell.grow(1), UI.INK)
  var on := i >= lit_from and i < lit_to
  c.draw_rect(cell, UI.GOLD if on else UI.FELT_DARK)
  if on:
   c.draw_rect(Rect2(cell.position, Vector2(10, 1)), UI.GOLD.lightened(0.45))
 # Five chapter studs under the strip; passed chapters are gold.
 for i in range(5):
  var p := at + Vector2(5 + i * 136.5, 12)
  _diamond(c, p.round(), UI.GOLD if i <= chapter_index else UI.MUTED.darkened(0.35))

func _diamond(c: CanvasItem, at: Vector2, color: Color) -> void:
 var rows := ["..X..", ".XXX.", "XXXXX", ".XXX.", "..X.."]
 UI.bitmap(c, at + Vector2(-2, -1), rows, UI.INK)
 UI.bitmap(c, at + Vector2(-2, -2), rows, color)
