extends Node2D

## Mobile-first title screen. The same pixel-cast bank used by the levels is
## used here, so the young Kabанбай keeps one consistent silhouette.
const Cast = preload("res://scripts/cast_motion.gd")
const YURT = preload("res://art/animation/yurt-interior.png")
const GOLD := Color("e9c781")
const CREAM := Color("f8e7bf")
const INK := Color("102f35")

var clock := 0.0
var menu_root: Control
var settings_panel: PanelContainer
var sound_on := true
var full_screen := false

func _ready() -> void:
 # The web demo opens straight into chapter I.
 if OS.has_feature("level1_only"):
  get_tree().call_deferred("change_scene_to_file", "res://scenes/main.tscn")
  return
 texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 _build_menu()
 queue_redraw()

func _process(delta: float) -> void:
 clock += delta
 queue_redraw()

func _style(fill: Color, border: Color, radius := 12, width := 2) -> StyleBoxFlat:
 var box := StyleBoxFlat.new()
 box.bg_color = fill
 box.border_color = border
 box.set_border_width_all(width)
 box.set_corner_radius_all(radius)
 box.content_margin_left = 18
 box.content_margin_right = 18
 box.content_margin_top = 10
 box.content_margin_bottom = 10
 return box

func _button(caption: String, at: Vector2, action: Callable) -> Button:
 var button := Button.new()
 button.text = caption
 button.position = at
 button.size = Vector2(300, 58)
 button.focus_mode = Control.FOCUS_NONE
 button.add_theme_font_size_override("font_size", 22)
 button.add_theme_color_override("font_color", CREAM)
 button.add_theme_color_override("font_hover_color", Color("fff5d1"))
 button.add_theme_stylebox_override("normal", _style(Color("102f35e6"), GOLD, 12, 2))
 button.add_theme_stylebox_override("hover", _style(Color("245c5c"), Color("fff0aa"), 12, 3))
 button.add_theme_stylebox_override("pressed", _style(Color("34766b"), Color("fff5c4"), 12, 3))
 button.pressed.connect(action)
 menu_root.add_child(button)
 return button

func _build_menu() -> void:
 var layer := CanvasLayer.new()
 add_child(layer)
 menu_root = Control.new()
 menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
 layer.add_child(menu_root)
 _button("ИГРАТЬ", Vector2(820, 385), _play)
 _button("ТРЕНИРОВОЧНАЯ БАЗА", Vector2(820, 455), _training)
 _button("НАСТРОЙКИ", Vector2(820, 525), _settings)
 var caption := Label.new()
 caption.text = "Путь батыра"
 caption.position = Vector2(820, 90)
 caption.size = Vector2(370, 60)
 caption.add_theme_font_size_override("font_size", 42)
 caption.add_theme_color_override("font_color", GOLD)
 caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
 menu_root.add_child(caption)
 var sub := Label.new()
 sub.text = "КАБАНБАЙ  ·  ПИКСЕЛЬНАЯ СТЕПЬ"
 sub.position = Vector2(820, 148)
 sub.size = Vector2(370, 30)
 sub.add_theme_font_size_override("font_size", 14)
 sub.add_theme_color_override("font_color", CREAM)
 sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
 menu_root.add_child(sub)

func _play() -> void:
 get_tree().change_scene_to_file("res://scenes/campaign_map.tscn")

func _training() -> void:
 get_tree().change_scene_to_file("res://scenes/main.tscn")

func _settings() -> void:
 if is_instance_valid(settings_panel):
  settings_panel.queue_free()
  settings_panel = null
  return
 settings_panel = PanelContainer.new()
 settings_panel.position = Vector2(730, 205)
 settings_panel.size = Vector2(480, 145)
 settings_panel.add_theme_stylebox_override("panel", _style(Color("0d2930ed"), GOLD, 14, 2))
 menu_root.add_child(settings_panel)
 var column := VBoxContainer.new()
 column.add_theme_constant_override("separation", 8)
 settings_panel.add_child(column)
 var title := Label.new()
 title.text = "НАСТРОЙКИ"
 title.add_theme_font_size_override("font_size", 18)
 title.add_theme_color_override("font_color", GOLD)
 title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 column.add_child(title)
 var sound := Button.new()
 sound.text = "Звук: ВКЛ" if sound_on else "Звук: ВЫКЛ"
 sound.add_theme_font_size_override("font_size", 16)
 sound.pressed.connect(func():
  sound_on = not sound_on
  sound.text = "Звук: ВКЛ" if sound_on else "Звук: ВЫКЛ"
 )
 column.add_child(sound)
 var close := Button.new()
 close.text = "Закрыть"
 close.add_theme_font_size_override("font_size", 16)
 close.pressed.connect(_settings)
 column.add_child(close)

func _draw() -> void:
 var viewport: Vector2 = get_viewport_rect().size
 draw_rect(Rect2(Vector2.ZERO, viewport), Color("0a2028"))
 if YURT:
  var source: Vector2 = YURT.get_size()
  draw_texture_rect_region(YURT, Rect2(Vector2.ZERO, viewport), Rect2(Vector2.ZERO, source), Color.WHITE)
 # A warm translucent vignette keeps menu text legible without hiding the
 # pixel-art yurt interior.
 draw_rect(Rect2(Vector2(viewport.x * .56, 0), Vector2(viewport.x * .44, viewport.y)), Color(0.02,0.10,0.12,0.42))
 var phase: float = fposmod(clock, 8.0)
 var going_right: bool = phase < 4.0
 var travel: float = pingpong(clock * 0.36, 1.0)
 var anchor: Vector2 = Vector2(300, 530).lerp(Vector2(620, 530), travel)
 var frame: float = fposmod(clock * 5.0, 6.0) if absf(anchor.x - 460.0)>12.0 else 0.0
 # Armor and weapons are deliberately anchored to the floor, not floating in
 # the room; they read as a small interactive dressing area.
 _draw_armor(Vector2(260, 530))
 _draw_weapon_rack(Vector2(650, 530))
 Cast.paint(self, "youth", 1 if going_right else 0, frame, anchor, 1.0 if going_right else -1.0, Cast.HERO_SCALE[0])
 draw_string(ThemeDB.fallback_font, Vector2(285, 635), "Доспехи", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("f3d49a"))
 draw_string(ThemeDB.fallback_font, Vector2(603, 635), "Оружие", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("f3d49a"))

func _draw_armor(at: Vector2) -> void:
 draw_line(at+Vector2(0,-155), at+Vector2(0,-38), Color("6e4735"), 7, true)
 draw_line(at+Vector2(-38,-128), at+Vector2(38,-128), Color("6e4735"), 5, true)
 draw_circle(at+Vector2(0,-154), 15, Color("c5a66c"))
 draw_colored_polygon(PackedVector2Array([at+Vector2(-31,-115),at+Vector2(31,-115),at+Vector2(43,-44),at+Vector2(-43,-44)]), Color("395d61"))
 draw_polyline(PackedVector2Array([at+Vector2(-31,-115),at+Vector2(31,-115),at+Vector2(43,-44),at+Vector2(-43,-44),at+Vector2(-31,-115)]), GOLD, 3, true)
 draw_line(at+Vector2(-2,-106),at+Vector2(-2,-49),Color("d39d55"),3,true)

func _draw_weapon_rack(at: Vector2) -> void:
 draw_line(at+Vector2(-32,-42),at+Vector2(-32,-164),Color("6e4735"),6,true)
 draw_line(at+Vector2(32,-42),at+Vector2(32,-164),Color("6e4735"),6,true)
 draw_line(at+Vector2(-45,-145),at+Vector2(45,-145),Color("6e4735"),5,true)
 draw_line(at+Vector2(-22,-150),at+Vector2(31,-70),Color("d5bd86"),4,true)
 draw_colored_polygon(PackedVector2Array([at+Vector2(26,-76),at+Vector2(40,-60),at+Vector2(23,-65)]),Color("e7d9aa"))
 draw_line(at+Vector2(-4,-146),at+Vector2(-50,-77),Color("8e5f40"),5,true)
 draw_colored_polygon(PackedVector2Array([at+Vector2(-56,-83),at+Vector2(-67,-70),at+Vector2(-51,-74)]),Color("e7d9aa"))
