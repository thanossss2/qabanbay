@tool
extends Button
@export var action := "attack"
## The super chamber fills from bottom to top. Normal attacks stay available.
@export var super_symbol := false
@export_range(0.0, 1.0) var charge_ratio := 1.0:
 set(value):
  var next:=clampf(value,0.0,1.0)
  if is_equal_approx(charge_ratio,next):return
  charge_ratio=next
  queue_redraw()

func _ready() -> void:
 mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
 # The round pixel face is drawn in _draw; no square theme box behind it.
 for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
  add_theme_stylebox_override(state, StyleBoxEmpty.new())
 tooltip_text = {"left":"Шаг влево   ·   A / ←","right":"Шаг вправо   ·   D / →","jump":"Прыжок   ·   Пробел","run":"Бег   ·   Удерживай K и направление","attack":"Копьё   ·   J / G","power":"Суперудар   ·   L · заряд от обычных попаданий"}.get(action, "")

const UI = preload("res://scripts/ui/pixel_ui.gd")
const ICONS := {
 "jump": [".....X.....", "....XXX....", "...XXXXX...", "..XXXXXXX..", ".XXXXXXXXX.", "....XXX....", "....XXX....", "....XXX....", "....XXX....", "....XXX...."],
 "attack": ["..........X..", ".........XXX.", "........XXXXX", "........XXX..", ".......XX.X..", "......XX.....", ".....XX......", "....XX.......", "...XX........", "..XX.........", ".XX.........."],
 "run": ["X...X......", "XX..XX.....", ".XX..XX....", "..XX..XX...", "...XX..XX..", "..XX..XX...", ".XX..XX....", "XX..XX.....", "X...X......"],
 "right": ["....X......", "....XX.....", "XXXXXXX....", "XXXXXXXX...", "XXXXXXX....", "....XX.....", "....X......"],
}

func _make_custom_tooltip(for_text: String) -> Object:
 var card := PanelContainer.new()
 card.add_theme_stylebox_override("panel", UI.plaque_style(UI.INDIGO, UI.GOLD, Vector4(14, 10, 14, 12)))
 var caption := Label.new()
 caption.text = for_text
 caption.add_theme_font_override("font", UI.font())
 caption.add_theme_font_size_override("font_size", 16)
 caption.add_theme_color_override("font_color", UI.WOOL)
 card.add_child(caption)
 return card

## Pixel-art round button on a ×2 grid: ink rim, gold ring, felt face.
## The super chamber fills the face from the bottom, row by row.
func _draw() -> void:
 var r := floorf(minf(size.x, size.y) * 0.5 / 2.0) - 2.0
 var c := (size * 0.25).floor()
 draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
 var face := UI.FELT if action in ["attack", "power"] else UI.INDIGO
 UI.disc(self, c + Vector2(0, 2), r + 1, Color(0, 0, 0, 0.4))
 UI.disc(self, c, r + 1, UI.INK)
 UI.disc(self, c, r, UI.GOLD if not is_pressed() else Color("fff0ad"))
 UI.disc(self, c, r - 2, UI.INK)
 UI.disc(self, c, r - 3, UI.INDIGO_DARK if super_symbol and charge_ratio < 0.999 else face)
 if super_symbol and charge_ratio > 0.0:
  var inner := r - 3
  var top := c.y + inner - floorf(2.0 * inner * charge_ratio)
  for y in range(int(top), int(c.y + inner) + 1):
   var dy := y - c.y
   var half := floori(sqrt(maxf(0.0, inner * inner - dy * dy)))
   draw_rect(Rect2(c.x - half, y, half * 2 + 1, 1), UI.FELT)
  if charge_ratio < 0.999:
   var dy2 := top - c.y
   var half2 := floori(sqrt(maxf(0.0, inner * inner - dy2 * dy2)))
   draw_rect(Rect2(c.x - half2, top, half2 * 2 + 1, 1), UI.GOLD)
 # Highlight arc: a short light row near the top of the face.
 draw_rect(Rect2(c.x - floorf(r * 0.4), c.y - r + 4, floorf(r * 0.8), 1), Color(1, 1, 1, 0.18))
 var ink := UI.WOOL if (not super_symbol or charge_ratio >= 0.999) else Color(UI.WOOL, 0.55)
 match action:
  "power":
   UI.horn(self, c, UI.GOLD if charge_ratio >= 0.999 else ink, 2, UI.INK)
  "left":
   var icon: Array = ICONS["right"]
   UI.bitmap(self, c - (UI.bitmap_size(icon, 2) * 0.5).floor() + Vector2(0, 1), icon, UI.INK, 2, true)
   UI.bitmap(self, c - (UI.bitmap_size(icon, 2) * 0.5).floor(), icon, ink, 2, true)
  _:
   var icon: Array = ICONS.get(action, ICONS["attack"])
   var px := 2 if action != "run" else 2
   var at := c - (UI.bitmap_size(icon, px) * 0.5).floor()
   UI.bitmap(self, at + Vector2(0, 1), icon, UI.INK, px)
   UI.bitmap(self, at, icon, ink, px)
 draw_set_transform(Vector2.ZERO)
