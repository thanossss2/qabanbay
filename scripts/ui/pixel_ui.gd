extends RefCounted
## Shared pixel-art UI kit for the title screen and the journey map.
## Everything is drawn on a 640×360 canvas that the scene scales ×2 with
## nearest filtering, so shapes, text and ornaments share one pixel grid.
## Palette follows Kazakh felt craft (syrmak / tekemet): madder red, cream
## wool, indigo, saffron gold.

const W := 640
const H := 360
const INK := Color("1a1210")
const FELT := Color("6e1f1a")
const FELT_DARK := Color("4a1512")
const INDIGO := Color("1d2a44")
const INDIGO_DARK := Color("121a2c")
const WOOL := Color("f3e3bf")
const GOLD := Color("f2c25b")
const GOLD_DARK := Color("b07a2a")
const SKY := Color("8fd0d6")
const MUTED := Color("b9a98a")

## Ram-horn motif (қошқар мүйіз), the most common Kazakh ornament.
const RAM_HORN := [
 ".XXX.....XXX.",
 "X...X...X...X",
 "X.X.X...X.X.X",
 "X..XX...XX..X",
 ".X..XX.XX..X.",
 "..X..XXX..X..",
 "......X......",
 ".....XXX.....",
 "....X.X.X....",
]
## Small border unit: two horns back to back.
const BAND := [
 ".XX...XX.",
 "X..X.X..X",
 "X.X..X.X.",
 ".X..XXX..",
 "...X.X.X.",
]
## Spear head cursor, pointing right.
const SPEAR := [
 "...X....",
 "...XX...",
 "XXXXXXX.",
 "XXXXXXXX",
 "XXXXXXX.",
 "...XX...",
 "...X....",
]
## Tumar amulet: a triangle charm, used as a completion mark.
const TUMAR := [
 "XXXXXXX",
 "X.....X",
 ".X.X.X.",
 ".X...X.",
 "..X.X..",
 "..X.X..",
 "...X...",
]
const LOCK := [
 "..XXX..",
 ".X...X.",
 ".X...X.",
 "XXXXXXX",
 "XXX.XXX",
 "XXX.XXX",
 "XXXXXXX",
]

static var _font: FontFile

static func font() -> Font:
 if _font == null:
  _font = load("res://art/fonts/PublicPixel.ttf")
  if _font:
   _font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
   _font.hinting = TextServer.HINTING_NONE
   _font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
   _font.generate_mipmaps = false
 return _font if _font else ThemeDB.fallback_font

static func width(text: String, size := 8) -> float:
 return font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Text with a hard 1-px drop shadow; align: 0 left, 1 centre, 2 right.
static func text(c: CanvasItem, at: Vector2, line: String, size := 8, color := WOOL, align := 0, shadow := INK) -> void:
 var x := at.x
 if align == 1:
  x -= floorf(width(line, size) * 0.5)
 elif align == 2:
  x -= width(line, size)
 var p := Vector2(roundf(x), roundf(at.y))
 if shadow.a > 0.0:
  c.draw_string(font(), p + Vector2(0, size / 8), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, shadow)
 c.draw_string(font(), p, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
 tails(c, p, line, size, color, shadow if shadow.a > 0.0 else Color(0, 0, 0, 0))

## Text with a full outline, for titles over busy art.
static func outlined(c: CanvasItem, at: Vector2, line: String, size: int, color: Color, outline := INK, depth := Color(0, 0, 0, 0), align := 1) -> void:
 var x := at.x
 if align == 1:
  x -= floorf(width(line, size) * 0.5)
 var p := Vector2(roundf(x), roundf(at.y))
 var step := maxi(1, size / 16)
 if depth.a > 0.0:
  for i in range(1, step * 3 + 1):
   c.draw_string(font(), p + Vector2(0, i), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, depth)
 for o in [Vector2(-step, 0), Vector2(step, 0), Vector2(0, -step), Vector2(0, step), Vector2(-step, -step), Vector2(step, step), Vector2(-step, step), Vector2(step, -step)]:
  c.draw_string(font(), p + o + Vector2(0, step * 3 if depth.a > 0.0 else 0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline)
  c.draw_string(font(), p + o, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline)
 c.draw_string(font(), p, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
 tails(c, p, line, size, color, outline)

## The font's Қ and Ң carry only a one-pixel tail; at large sizes we extend
## it below the baseline so Kazakh letters never read as К and Н.
static func tails(c: CanvasItem, p: Vector2, line: String, size: int, color: Color, outline := INK) -> void:
 var px := maxi(1, size / 8)
 for i in range(line.length()):
  if line[i] in ["Қ", "Ң", "қ", "ң"]:
   var r := Rect2(p.x + i * size + 6 * px, p.y, px, px * 2)
   if size >= 16:
    c.draw_rect(r.grow(px), outline)
   else:
    c.draw_rect(Rect2(r.position + Vector2(0, 1), r.size), outline)
   c.draw_rect(r, color)

## Word-wrapped text; returns the number of lines drawn.
static func wrapped(c: CanvasItem, at: Vector2, line: String, max_width: float, size := 8, color := WOOL, spacing := 3) -> int:
 var rows := wrap_lines(line, max_width, size)
 for i in range(rows.size()):
  text(c, at + Vector2(0, i * (size + spacing)), rows[i], size, color)
 return rows.size()

static func wrap_lines(line: String, max_width: float, size := 8) -> PackedStringArray:
 var rows := PackedStringArray()
 var current := ""
 for word in line.split(" ", false):
  var trial := word if current == "" else current + " " + word
  if width(trial, size) > max_width and current != "":
   rows.append(current)
   current = word
  else:
   current = trial
 if current != "":
  rows.append(current)
 return rows

static func bitmap(c: CanvasItem, at: Vector2, rows: Array, color: Color, px := 1, flip := false) -> void:
 for y in range(rows.size()):
  var row: String = rows[y]
  for x in range(row.length()):
   if row[x] == "X":
    var col := row.length() - 1 - x if flip else x
    c.draw_rect(Rect2(at + Vector2(col * px, y * px), Vector2(px, px)), color)

static func bitmap_size(rows: Array, px := 1) -> Vector2:
 return Vector2(String(rows[0]).length(), rows.size()) * px

## Felt plaque: dark outline, red felt, cream stitched rim, horn corners.
static func plaque(c: CanvasItem, r: Rect2, fill := FELT, rim := WOOL, corners := true) -> void:
 r = Rect2(r.position.round(), r.size.round())
 c.draw_rect(Rect2(r.position + Vector2(2, 2), r.size), Color(0, 0, 0, 0.35))
 c.draw_rect(r, INK)
 c.draw_rect(r.grow(-1), fill)
 c.draw_rect(Rect2(r.position + Vector2(1, r.size.y - 3), Vector2(r.size.x - 2, 2)), fill.darkened(0.3))
 # Stitched rim: dashes like hand sewing on felt.
 var inner := r.grow(-3)
 var x := inner.position.x
 while x < inner.end.x:
  c.draw_rect(Rect2(x, inner.position.y, 2, 1), rim)
  c.draw_rect(Rect2(x, inner.end.y - 1, 2, 1), rim)
  x += 4
 var y := inner.position.y
 while y < inner.end.y:
  c.draw_rect(Rect2(inner.position.x, y, 1, 2), rim)
  c.draw_rect(Rect2(inner.end.x - 1, y, 1, 2), rim)
  y += 4
 if corners and r.size.x > 40 and r.size.y > 24:
  for corner in [r.position + Vector2(-3, -3), Vector2(r.end.x - 10, r.position.y - 3)]:
   _corner(c, corner, rim)

static func _corner(c: CanvasItem, at: Vector2, color: Color) -> void:
 # A small diamond stud, like the metal bosses on a chest.
 var stud := ["..X..", ".XXX.", "XX.XX", ".XXX.", "..X.."]
 for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
  bitmap(c, at + Vector2(1, 1) + o, stud, INK)
 bitmap(c, at + Vector2(1, 1), stud, color)

## Keyboard key cap for control hints.
static func keycap(c: CanvasItem, at: Vector2, label: String) -> float:
 var w := width(label) + 7
 var r := Rect2(at, Vector2(w, 13))
 c.draw_rect(Rect2(r.position + Vector2(0, 2), r.size), INK)
 c.draw_rect(r, INK)
 c.draw_rect(r.grow(-1), Color("d9cfb8"))
 c.draw_rect(Rect2(r.position + Vector2(1, r.size.y - 3), Vector2(r.size.x - 2, 2)), Color("9c8f78"))
 text(c, at + Vector2(4, 10), label, 8, INK, 0, Color(0, 0, 0, 0))
 return w

## Repeating ornament band (like the border of a syrmak rug).
static func band(c: CanvasItem, r: Rect2, base := FELT, motif := WOOL) -> void:
 c.draw_rect(r, INK)
 c.draw_rect(r.grow(-1), base)
 var unit := 10
 var x := r.position.x + 2
 var y := r.position.y + floorf((r.size.y - 5) * 0.5)
 var flip := false
 while x + 9 <= r.end.x - 1:
  bitmap(c, Vector2(x, y), BAND, motif, 1, flip)
  flip = not flip
  x += unit

static func horn(c: CanvasItem, center: Vector2, color: Color, px := 1, outline := Color(0, 0, 0, 0)) -> void:
 var size := bitmap_size(RAM_HORN, px)
 var at := (center - size * 0.5).round()
 if outline.a > 0.0:
  for o in [Vector2(-px, 0), Vector2(px, 0), Vector2(0, -px), Vector2(0, px)]:
   bitmap(c, at + o, RAM_HORN, outline, px)
 bitmap(c, at, RAM_HORN, color, px)

## Chunky pixel circle (no anti-aliasing); filled when width <= 0.
static func disc(c: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
 var r := int(radius)
 for y in range(-r, r + 1):
  var half := floori(sqrt(maxf(0.0, (radius + 0.5) * (radius + 0.5) - y * y)))
  c.draw_rect(Rect2(center.x - half, center.y + y, half * 2 + 1, 1), color)

static func ring(c: CanvasItem, center: Vector2, radius: float, color: Color, thickness := 1) -> void:
 var r := int(radius)
 for y in range(-r, r + 1):
  var outer := floori(sqrt(maxf(0.0, (radius + 0.5) * (radius + 0.5) - y * y)))
  var inner_r := radius - thickness + 0.5
  var inner := floori(sqrt(maxf(0.0, inner_r * inner_r - y * y))) if absf(y) < inner_r else -1
  c.draw_rect(Rect2(center.x - outer, center.y + y, outer - inner, 1), color)
  c.draw_rect(Rect2(center.x + inner + 1, center.y + y, outer - inner, 1), color)

## Small segmented meter for volume settings.
static func meter(c: CanvasItem, at: Vector2, value: int, total := 10, on := GOLD, off := Color(1, 1, 1, 0.18)) -> void:
 for i in range(total):
  var r := Rect2(at + Vector2(i * 7, 0), Vector2(5, 7))
  c.draw_rect(r.grow(1), INK)
  c.draw_rect(r, on if i < value else off)
  if i < value:
   c.draw_rect(Rect2(r.position, Vector2(5, 1)), on.lightened(0.4))

## Soft pixel cloud built from stacked discs (fog over unknown lands).
static func cloud(c: CanvasItem, center: Vector2, scale_value: float, color: Color) -> void:
 var shade := Color(color.darkened(0.18), color.a)
 for blob in [[-14, 3, 9], [0, 0, 12], [14, 2, 10], [-6, -6, 9], [8, -6, 8], [24, 5, 7], [-24, 5, 7]]:
  disc(c, center + Vector2(blob[0], blob[1] + 3) * scale_value, blob[2] * scale_value, shade)
 for blob in [[-14, 3, 9], [0, 0, 12], [14, 2, 10], [-6, -6, 9], [8, -6, 8], [24, 5, 7], [-24, 5, 7]]:
  disc(c, center + Vector2(blob[0], blob[1]) * scale_value, blob[2] * scale_value, color)

## Pixelates a large painting down to the canvas grid once, so painted art
## sits on the same pixel grid as the sprites and text.
static func pixelate(path: String, source: Rect2, target: Vector2i) -> ImageTexture:
 var texture: Texture2D = load(path)
 var image := texture.get_image()
 if image.is_compressed():
  image.decompress()
 image = image.get_region(Rect2i(source))
 image.resize(target.x, target.y, Image.INTERPOLATE_LANCZOS)
 return ImageTexture.create_from_image(image)

## Felt plaque as a nine-patch StyleBox for regular Controls (panels,
## buttons). Pixels are doubled so it matches the ×2 menu canvas.
## pad: content margins left, top, right, bottom in screen pixels.
static func plaque_style(fill: Color, rim: Color, pad := Vector4(16, 12, 16, 12)) -> StyleBoxTexture:
 var n := 16
 var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
 image.fill(fill)
 for i in range(n):
  for edge in [Vector2i(i, 0), Vector2i(i, n - 1), Vector2i(0, i), Vector2i(n - 1, i)]:
   image.set_pixelv(edge, INK)
  if i > 0 and i < n - 1:
   image.set_pixel(i, n - 2, fill.darkened(0.3))
  # Stitches: two pixels on, two off, three pixels in from the edge.
  if i >= 3 and i <= n - 4 and (i + 1) % 4 < 2:
   image.set_pixel(i, 3, rim)
   image.set_pixel(i, n - 4, rim)
   image.set_pixel(3, i, rim)
   image.set_pixel(n - 4, i, rim)
 image.resize(n * 2, n * 2, Image.INTERPOLATE_NEAREST)
 var box := StyleBoxTexture.new()
 box.texture = ImageTexture.create_from_image(image)
 box.set_texture_margin_all(12)
 box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
 box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
 box.content_margin_left = pad.x
 box.content_margin_top = pad.y
 box.content_margin_right = pad.z
 box.content_margin_bottom = pad.w
 return box

## Wraps a canvas draw in the ×2 nearest-neighbour viewport used by menus.
static func make_canvas(owner: Node) -> Node2D:
 # Fixed 640×360 viewport drawn at ×2: the project's canvas_items stretch
 # then fits 1280×720 to any window, the same way on desktop and web.
 var container := SubViewportContainer.new()
 container.stretch = false
 container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 container.mouse_filter = Control.MOUSE_FILTER_IGNORE
 container.position = Vector2.ZERO
 container.size = Vector2(W, H)
 container.scale = Vector2(2, 2)
 var layer := CanvasLayer.new()
 owner.add_child(layer)
 layer.add_child(container)
 var view := SubViewport.new()
 view.size = Vector2i(W, H)
 view.transparent_bg = false
 view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
 view.handle_input_locally = false
 view.gui_disable_input = true
 container.add_child(view)
 var canvas := Node2D.new()
 view.add_child(canvas)
 return canvas
