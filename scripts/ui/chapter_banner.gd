extends Control
## Mobile-safe chapter plate. It is drawn at native pixels, without any external UI art.

const GOLD := Color("#e0b76c")
const INK := Color("#102d34")
const CREAM := Color("#fff0cb")
const ROMAN := ["I", "II", "III", "IV", "V"]

var chapter := 1
var objective := ""

func set_objective(chapter_number: int, text: String) -> void:
 chapter = clampi(chapter_number, 1, 5)
 objective = text
 queue_redraw()

var _plate: StyleBox

func _draw() -> void:
 # Same felt plaque and pixel font as the title menu (UI kit, ×2 pixels).
 var UI = preload("res://scripts/ui/pixel_ui.gd")
 # Kept in a member: a style made inside _draw would be freed before the
 # frame renders and show up as a white box.
 if _plate == null:
  _plate = UI.plaque_style(Color(UI.INDIGO, 0.95), UI.GOLD)
 draw_style_box(_plate, Rect2(Vector2.ZERO, size))
 var font: Font = UI.font()
 var title := ("%s ТАРАУ" if chapter <= 2 and preload("res://scripts/kazakh.gd").enabled else "ГЛАВА %s") % ROMAN[chapter - 1]
 var title_width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x * 2.0
 draw_set_transform(Vector2(roundf((size.x - title_width) * 0.5), 10), 0.0, Vector2(2, 2))
 draw_string(font, Vector2(0, 8), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UI.GOLD)
 draw_set_transform(Vector2.ZERO)
 # Long objectives drop to the small size instead of spilling out.
 var text_size := 16 if font.get_string_size(objective, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= size.x - 28 else 8
 var text_width := font.get_string_size(objective, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
 var x := roundf(maxf(12.0, (size.x - text_width) * 0.5))
 draw_string(font, Vector2(x, 50), objective, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, UI.INK)
 draw_string(font, Vector2(x, 48), objective, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, UI.WOOL)
