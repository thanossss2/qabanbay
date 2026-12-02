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

func _draw() -> void:
 var plate := Rect2(0, 0, size.x, size.y)
 draw_rect(Rect2(3, 4, plate.size.x, plate.size.y), Color(0.02, 0.06, 0.06, 0.42))
 draw_rect(plate, INK)
 draw_rect(plate, GOLD, false, 2)
 _corner(Vector2(8, 8), 1.0, 1.0)
 _corner(Vector2(size.x - 8, 8), -1.0, 1.0)
 _corner(Vector2(8, size.y - 8), 1.0, -1.0)
 _corner(Vector2(size.x - 8, size.y - 8), -1.0, -1.0)
 var title := ("%s ТАРАУ" if chapter == 1 else "ГЛАВА %s") % ROMAN[chapter - 1]
 var title_width := ThemeDB.fallback_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
 draw_string(ThemeDB.fallback_font, Vector2((size.x - title_width) * 0.5, 19), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GOLD)
 draw_line(Vector2(22, 25), Vector2(size.x - 22, 25), Color("#466963"), 1)
 var text_width := size.x - 34
 draw_multiline_string(ThemeDB.fallback_font, Vector2(17, 45), objective, HORIZONTAL_ALIGNMENT_CENTER, text_width, 15, -1, CREAM)

func _corner(at: Vector2, x_direction: float, y_direction: float) -> void:
 draw_line(at, at + Vector2(13 * x_direction, 0), GOLD, 2)
 draw_line(at, at + Vector2(0, 9 * y_direction), GOLD, 2)
 draw_line(at + Vector2(6 * x_direction, 0), at + Vector2(10 * x_direction, 4 * y_direction), GOLD, 1)
