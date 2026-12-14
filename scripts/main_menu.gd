extends Node2D
## Title screen: sunset over the Zaysan aul. Young Erasyl keeps watch by a
## camp fire, his horse grazes, an eagle circles. The menu is a column of
## felt-stitched words with a spear-head cursor; a Kazakh proverb rotates
## at the bottom. Drawn on a 640×360 pixel canvas scaled ×2.
const UI = preload("res://scripts/ui/pixel_ui.gd")
const Settings = preload("res://scripts/settings.gd")
const Cast = preload("res://scripts/cast_motion.gd")
const Sound = preload("res://scripts/audio.gd")
const MAP_SCENE := "res://scenes/campaign_map.tscn"

enum State { SPLASH, MAIN, SETTINGS, CONTROLS, LEAVING }

const PROVERBS_KK := [
 "Бірлік бар жерде — тірлік бар.",
 "Отан — оттан да ыстық.",
 "Ер бір өледі, қорқақ мың өледі.",
 "Ел іргесі — ер.",
]
const PROVERBS_RU := [
 "Где единство — там и жизнь.",
 "Родина дороже огня.",
 "Храбрый умирает однажды, трус — тысячу раз.",
 "Опора народа — его батыр.",
]

var canvas: Node2D
var actors: Node2D
var overlay: Node2D
var backdrop: ImageTexture
var sound: Node
var state := State.SPLASH
var clock := 0.0
var intro := 0.0 # 0 splash title → 1 menu title
var fade := 1.0
var selected := 0
var setting_row := 0
var hover_x: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var leave_action := ""
var music_started := false
var sparkles: Array[Vector3] = []

func _ready() -> void:
 Settings.ensure_loaded()
 canvas = UI.make_canvas(self)
 canvas.draw.connect(_paint_world)
 # Sprites are smoothed when shrunk onto the pixel grid, then the whole
 # canvas is enlarged with hard pixels.
 actors = Node2D.new()
 actors.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
 canvas.add_child(actors)
 actors.draw.connect(_paint_actors)
 overlay = Node2D.new()
 canvas.add_child(overlay)
 overlay.draw.connect(_paint_ui)
 backdrop = UI.pixelate("res://art/animation/zaysan-aul.png", Rect2(0, 0, 1774, 887), Vector2i(720, 360))
 var rng := RandomNumberGenerator.new()
 rng.seed = 7
 for i in range(46):
  sparkles.append(Vector3(rng.randf_range(0, 720), rng.randf_range(162, 236), rng.randf_range(0, TAU)))
 sound = Sound.new()
 add_child(sound)
 sound.set_chapter(1)

func _items() -> Array:
 var list := [["play", Settings.tr2("ОЙНАУ", "ИГРАТЬ")], ["settings", Settings.tr2("БАПТАУЛАР", "НАСТРОЙКИ")], ["controls", Settings.tr2("БАСҚАРУ", "УПРАВЛЕНИЕ")]]
 if not OS.has_feature("web") and not OS.has_feature("mobile"):
  list.append(["quit", Settings.tr2("ШЫҒУ", "ВЫХОД")])
 return list

func _setting_rows() -> Array:
 var on := Settings.tr2("ҚОСУЛЫ", "ВКЛ")
 var off := Settings.tr2("ӨШІРУЛІ", "ВЫКЛ")
 return [
  ["music", Settings.tr2("МУЗЫКА", "МУЗЫКА"), Settings.music],
  ["sfx", Settings.tr2("ДЫБЫСТАР", "ЗВУКИ"), Settings.sfx],
  ["fullscreen", Settings.tr2("ТОЛЫҚ ЭКРАН", "ПОЛНЫЙ ЭКРАН"), on if Settings.fullscreen else off],
  ["shake", Settings.tr2("ЭКРАН ДІРІЛІ", "ТРЯСКА ЭКРАНА"), on if Settings.shake else off],
  ["language", Settings.tr2("ТІЛ", "ЯЗЫК"), "ҚАЗАҚША" if Settings.kazakh() else "РУССКИЙ"],
  ["back", Settings.tr2("АРТҚА", "НАЗАД"), ""],
 ]

func _process(delta: float) -> void:
 clock += delta
 if state == State.LEAVING:
  fade = minf(1.0, fade + delta * 2.2)
  if fade >= 1.0:
   _finish_leave()
 else:
  fade = maxf(0.0, fade - delta * 1.1)
 if state != State.SPLASH:
  intro = minf(1.0, intro + delta * 2.4)
 for i in range(hover_x.size()):
  hover_x[i] = lerpf(hover_x[i], 6.0 if (i == selected and state == State.MAIN) else 0.0, minf(1.0, delta * 14.0))
 canvas.queue_redraw()
 actors.queue_redraw()
 overlay.queue_redraw()

# --- input -------------------------------------------------------------

func _input(event: InputEvent) -> void:
 if state == State.LEAVING:
  return
 if event is InputEventKey and event.pressed and not event.echo:
  var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
  _key(key)
 elif event is InputEventKey and event.pressed and event.echo:
  var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
  if key in [KEY_UP, KEY_DOWN, KEY_W, KEY_S, KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]:
   _key(key)
 elif event is InputEventMouseMotion:
  _hover(event.position / 2.0)
 elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
  _click(event.position / 2.0)
 elif event is InputEventJoypadButton and event.pressed:
  match event.button_index:
   JOY_BUTTON_DPAD_UP: _key(KEY_UP)
   JOY_BUTTON_DPAD_DOWN: _key(KEY_DOWN)
   JOY_BUTTON_DPAD_LEFT: _key(KEY_LEFT)
   JOY_BUTTON_DPAD_RIGHT: _key(KEY_RIGHT)
   JOY_BUTTON_A: _key(KEY_ENTER)
   JOY_BUTTON_B: _key(KEY_ESCAPE)
   _: _key(KEY_ENTER)

func _key(key: int) -> void:
 match state:
  State.SPLASH:
   _wake()
  State.MAIN:
   if key in [KEY_UP, KEY_W]:
    _move(-1)
   elif key in [KEY_DOWN, KEY_S]:
    _move(1)
   elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
    _activate(_items()[selected][0])
  State.SETTINGS:
   if key in [KEY_UP, KEY_W]:
    setting_row = posmod(setting_row - 1, _setting_rows().size())
    sound.play("step")
   elif key in [KEY_DOWN, KEY_S]:
    setting_row = posmod(setting_row + 1, _setting_rows().size())
    sound.play("step")
   elif key in [KEY_LEFT, KEY_A]:
    _change(_setting_rows()[setting_row][0], -1)
   elif key in [KEY_RIGHT, KEY_D]:
    _change(_setting_rows()[setting_row][0], 1)
   elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
    _change(_setting_rows()[setting_row][0], 1)
   elif key == KEY_ESCAPE:
    _back()
  State.CONTROLS:
   if key in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
    _back()

func _wake() -> void:
 state = State.MAIN
 sound.play("horse")
 if not music_started:
  music_started = true
  sound.start_score()

func _move(step: int) -> void:
 selected = posmod(selected + step, _items().size())
 sound.play("step")

func _activate(action: String) -> void:
 match action:
  "play", "quit":
   sound.play("spear")
   leave_action = action
   state = State.LEAVING
  "settings":
   sound.play("pickup")
   setting_row = 0
   state = State.SETTINGS
  "controls":
   sound.play("pickup")
   state = State.CONTROLS

func _back() -> void:
 sound.play("dodge")
 state = State.MAIN

func _change(id: String, step: int) -> void:
 match id:
  "music":
   Settings.music = clampi(Settings.music + step, 0, 10)
  "sfx":
   Settings.sfx = clampi(Settings.sfx + step, 0, 10)
  "fullscreen":
   Settings.fullscreen = not Settings.fullscreen
  "shake":
   Settings.shake = not Settings.shake
  "language":
   Settings.language = "ru" if Settings.kazakh() else "kk"
  "back":
   Settings.save()
   _back()
   return
 Settings.apply()
 Settings.save()
 sound.play("pickup")

func _finish_leave() -> void:
 set_process(false)
 if leave_action == "quit":
  get_tree().quit()
 else:
  get_tree().change_scene_to_file(MAP_SCENE)

func _menu_rect(i: int) -> Rect2:
 return Rect2(28, 132 + i * 28, 210, 24)

func _setting_rect(i: int) -> Rect2:
 return Rect2(32, 132 + i * 22, 300, 20)

func _hover(p: Vector2) -> void:
 if state == State.MAIN:
  for i in range(_items().size()):
   if _menu_rect(i).has_point(p) and selected != i:
    selected = i
    sound.play("step")
 elif state == State.SETTINGS:
  for i in range(_setting_rows().size()):
   if _setting_rect(i).has_point(p) and setting_row != i:
    setting_row = i

func _click(p: Vector2) -> void:
 match state:
  State.SPLASH:
   _wake()
  State.MAIN:
   for i in range(_items().size()):
    if _menu_rect(i).has_point(p):
     selected = i
     _activate(_items()[i][0])
  State.SETTINGS:
   for i in range(_setting_rows().size()):
    if _setting_rect(i).has_point(p):
     setting_row = i
     var id: String = _setting_rows()[i][0]
     if id in ["music", "sfx"]:
      # Clicking the meter sets the level directly; left of it lowers.
      var level := int(floor((p.x - 190.0) / 7.0)) + 1
      if p.x >= 186.0:
       if id == "music": Settings.music = clampi(level, 0, 10)
       else: Settings.sfx = clampi(level, 0, 10)
       _change(id, 0)
      else:
       _change(id, 1)
     else:
      _change(id, 1)
  State.CONTROLS:
   _back()

# --- drawing -----------------------------------------------------------

func _pan() -> float:
 return -roundf(pingpong(clock * 1.6, 80.0))

func _paint_world() -> void:
 var c := canvas
 var pan := _pan()
 c.draw_texture(backdrop, Vector2(pan, 0))
 # Sun breathing behind the haze.
 var sun := Vector2(135 + pan, 101)
 var glow := 0.5 + 0.5 * sin(clock * 0.9)
 UI.disc(c, sun, 22 + glow * 2, Color(1.0, 0.78, 0.45, 0.10))
 UI.disc(c, sun, 15 + glow, Color(1.0, 0.85, 0.55, 0.14))
 # Light glinting on the lake.
 for s in sparkles:
  var a := sin(clock * 2.2 + s.z) * 0.5 + 0.5
  if a > 0.72:
   var p := Vector2(roundf(s.x + pan), roundf(s.y))
   var tone := Color(1.0, 0.93, 0.78, (a - 0.72) * 3.0)
   c.draw_rect(Rect2(p, Vector2(2 if s.z > PI else 1, 1)), tone)
 _birds(c)
 _eagle(c, Vector2(420 + pan * 0.6, 58))
 # Dusk deepens towards the left so the menu reads clearly.
 for x in range(0, 300, 4):
  var a := 0.62 * (1.0 - x / 300.0) * intro + 0.25 * (1.0 - x / 300.0)
  c.draw_rect(Rect2(x, 0, 4, 360), Color(0.05, 0.04, 0.08, a))

func _birds(c: CanvasItem) -> void:
 for i in range(5):
  var x := fposmod(clock * (9.0 + i * 1.3) + i * 150.0, 760.0) - 60.0
  var y := 46.0 + i * 9.0 + sin(clock * 1.5 + i) * 2.0
  var flap := int(clock * 6.0 + i) % 2
  var col := Color(0.16, 0.1, 0.14, 0.75)
  c.draw_rect(Rect2(x, y, 1, 1), col)
  c.draw_rect(Rect2(x - 2, y - flap, 2, 1), col)
  c.draw_rect(Rect2(x + 1, y - flap, 2, 1), col)

## Golden eagle (бүркіт) gliding in slow circles over the aul.
func _eagle(c: CanvasItem, center: Vector2) -> void:
 var angle := clock * 0.35
 var p := (center + Vector2(cos(angle) * 46.0, sin(angle) * 12.0)).round()
 var flap := sin(clock * 3.0) > 0.85
 var col := Color(0.14, 0.09, 0.1, 0.9)
 var wings := [
  "XX.........XX",
  ".XXX.....XXX.",
  "...XXX.XXX...",
  ".....XXX.....",
  "......X......",
 ] if not flap else [
  ".............",
  "XXXXX...XXXXX",
  "....XXXXX....",
  ".....XXX.....",
  "......X......",
 ]
 UI.bitmap(c, p - Vector2(6, 2), wings, col)

func _paint_actors() -> void:
 var c := actors
 var ground := 334.0
 # Horse grazing behind the boy, then the boy with his spear.
 Cast.paint(c, "herd", 0, clock * 1.4, Vector2(590, ground + 1), -1.0, 0.64)
 _fire(c, Vector2(448, ground))
 Cast.paint(c, "youth", Cast.HERO_ROWS["idle"], clock * 2.0, Vector2(512, ground), -1.0, 0.56)

func _fire(c: CanvasItem, at: Vector2) -> void:
 # Stone ring, crossed logs, a warm pool of light and pixel flames.
 var flicker := 0.03 * sin(clock * 9.0) + 0.02 * sin(clock * 23.0)
 UI.disc(c, at + Vector2(0, -10), 44, Color(1.0, 0.55, 0.2, 0.06 + flicker))
 UI.disc(c, at + Vector2(0, -8), 26, Color(1.0, 0.65, 0.3, 0.08 + flicker))
 for i in range(7):
  var sx := at.x - 15 + i * 5
  c.draw_rect(Rect2(sx, at.y - 3, 4, 3), Color("6d6460") if i % 2 else Color("8a807a"))
 c.draw_line(at + Vector2(-12, -2), at + Vector2(10, -8), Color("4a2c1c"), 3)
 c.draw_line(at + Vector2(12, -2), at + Vector2(-10, -8), Color("6b3f26"), 3)
 for i in range(9):
  var h := 7.0 + 11.0 * absf(sin(clock * (6.0 + i * 0.7) + i * 1.7)) * (1.0 - absf(i - 4) / 6.0)
  var x := at.x - 9 + i * 2
  c.draw_rect(Rect2(x, at.y - 6 - h, 2, h), Color("c8461f"))
  c.draw_rect(Rect2(x, at.y - 6 - h * 0.75, 2, h * 0.75), Color("f08a2c"))
  if absf(i - 4) <= 2:
   c.draw_rect(Rect2(x, at.y - 6 - h * 0.45, 2, h * 0.45), Color("ffd76a"))
 for i in range(6):
  var t := fposmod(clock * 0.7 + i * 0.19, 1.0)
  var spark := at + Vector2(sin(i * 3.0 + clock * 2.0) * 9.0 * t, -18 - t * 46)
  c.draw_rect(Rect2(spark.round(), Vector2(1, 1)), Color(1.0, 0.8, 0.4, 1.0 - t))

func _paint_ui() -> void:
 var c := overlay
 _title(c)
 match state:
  State.SPLASH:
   if fmod(clock, 1.2) < 0.8:
    UI.text(c, Vector2(320, 300), Settings.tr2("БАСТАУ ҮШІН БАСЫҢЫЗ", "НАЖМИТЕ, ЧТОБЫ НАЧАТЬ"), 8, UI.WOOL, 1)
  State.MAIN, State.LEAVING:
   _main_list(c)
  State.SETTINGS:
   _settings_panel(c)
  State.CONTROLS:
   _controls_panel(c)
 if state != State.SPLASH:
  _footer(c)
 if fade > 0.0:
  c.draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.015, 0.03, fade))

func _title(c: CanvasItem) -> void:
 var t := smoothstep(0.0, 1.0, intro)
 var center := Vector2(320, 140).lerp(Vector2(148, 70), t)
 var bob := roundf(sin(clock * 1.3) * 1.5) * (1.0 - t)
 UI.horn(c, center + Vector2(0, -44 + bob), UI.GOLD, 2, UI.INK)
 UI.outlined(c, center + Vector2(0, bob), "ҚАБАНБАЙ", 32, UI.GOLD, UI.INK, UI.GOLD_DARK.darkened(0.35))
 var sub := "БАТЫРЛАР ЖОЛЫ"
 var y := center.y + 22 + bob
 UI.text(c, Vector2(center.x, y), sub, 8, UI.WOOL, 1)
 var half := UI.width(sub) * 0.5 + 8
 for side in [-1, 1]:
  var x0: float = center.x + side * half
  for k in range(5):
   c.draw_rect(Rect2(x0 + side * k * 4 - (2 if side < 0 else 0), y - 5, 2, 2), UI.GOLD if k % 2 == 0 else UI.GOLD_DARK)

func _cursor(c: CanvasItem, at: Vector2) -> void:
 var bob := roundf(sin(clock * 6.0) * 1.5)
 UI.bitmap(c, at + Vector2(bob + 1, 1), UI.SPEAR, UI.INK, 2)
 UI.bitmap(c, at + Vector2(bob, 0), UI.SPEAR, UI.GOLD, 2)

func _main_list(c: CanvasItem) -> void:
 var items := _items()
 for i in range(items.size()):
  var r := _menu_rect(i)
  var on := i == selected
  var x := r.position.x + 18 + roundf(hover_x[i])
  var base := r.position.y + 18
  var appear := clampf(intro * 3.0 - i * 0.35, 0.0, 1.0)
  if appear <= 0.0:
   continue
  var col := UI.GOLD if on else Color(UI.WOOL, 0.8 * appear)
  UI.text(c, Vector2(x - (1.0 - appear) * 20.0, base), items[i][1], 16, col, 0, Color(UI.INK, appear))
  if on:
   _cursor(c, Vector2(r.position.x - 6, base - 15))
   var w := UI.width(items[i][1], 16)
   var grow := minf(1.0, fmod(clock, 100.0) * 4.0)
   for k in range(int(w * grow / 4.0)):
    c.draw_rect(Rect2(x + k * 4, base + 4, 2, 1), UI.GOLD if k % 2 == 0 else UI.GOLD_DARK)

func _settings_panel(c: CanvasItem) -> void:
 var rows := _setting_rows()
 UI.plaque(c, Rect2(18, 106, 330, 160), UI.INDIGO, UI.GOLD)
 UI.text(c, Vector2(183, 124), Settings.tr2("БАПТАУЛАР", "НАСТРОЙКИ"), 8, UI.GOLD, 1)
 for i in range(rows.size()):
  var r := _setting_rect(i)
  var on := i == setting_row
  var base := r.position.y + 14
  var id: String = rows[i][0]
  if on:
   UI.bitmap(c, Vector2(26 + roundf(sin(clock * 6.0)), base - 7), UI.SPEAR, UI.GOLD)
  UI.text(c, Vector2(40, base), rows[i][1], 8, UI.GOLD if on else UI.WOOL)
  if id in ["music", "sfx"]:
   UI.meter(c, Vector2(190, base - 7), rows[i][2], 10, UI.GOLD if on else UI.WOOL)
  elif id != "back":
   var value: String = rows[i][2]
   UI.text(c, Vector2(225, base), value, 8, UI.GOLD if on else UI.WOOL, 1)
   if on:
    UI.text(c, Vector2(190, base), "◀", 8, UI.GOLD)
    UI.text(c, Vector2(254, base), "▶", 8, UI.GOLD)

func _controls_panel(c: CanvasItem) -> void:
 UI.plaque(c, Rect2(18, 106, 360, 176), UI.INDIGO, UI.GOLD)
 UI.text(c, Vector2(198, 124), Settings.tr2("БАСҚАРУ", "УПРАВЛЕНИЕ"), 8, UI.GOLD, 1)
 var rows := [
  ["A  D  ←  →", Settings.tr2("ЖҮРУ", "ХОДЬБА")],
  ["K  ←  →", Settings.tr2("ЖҮГІРУ", "БЕГ")],
  [Settings.tr2("БОС ОРЫН", "ПРОБЕЛ"), Settings.tr2("СЕКІРУ", "ПРЫЖОК")],
  ["J  G", Settings.tr2("НАЙЗА · КОМБО", "КОПЬЁ · КОМБО")],
  ["L", Settings.tr2("АЙБАТ СОҚҚЫ", "СУПЕРУДАР")],
  ["ESC", Settings.tr2("ҮЗІЛІС", "ПАУЗА")],
  ["M", Settings.tr2("ДЫБЫС", "ЗВУК")],
 ]
 for i in range(rows.size()):
  var y := 144 + i * 18
  var x := 34.0
  for part in String(rows[i][0]).split("  "):
   x += UI.keycap(c, Vector2(x, y - 10), part) + 4
  UI.text(c, Vector2(170, y), rows[i][1], 8, UI.WOOL)
 UI.text(c, Vector2(198, 274), Settings.tr2("ESC — АРТҚА", "ESC — НАЗАД"), 8, UI.MUTED, 1)

func _footer(c: CanvasItem) -> void:
 var list := PROVERBS_KK if Settings.kazakh() else PROVERBS_RU
 var period := 9.0
 var index := int(clock / period) % list.size()
 var local := fmod(clock, period)
 var alpha := clampf(minf(local, period - local) * 1.5, 0.0, 1.0) * intro
 UI.text(c, Vector2(16, 352), "«" + list[index] + "»", 8, Color(UI.WOOL, 0.85 * alpha))
 var hint := Settings.tr2("↑↓ ТАҢДАУ   ENTER ОК", "↑↓ ВЫБОР   ENTER ОК") if state == State.MAIN else Settings.tr2("← → ӨЗГЕРТУ   ESC АРТҚА", "← → ИЗМЕНИТЬ   ESC НАЗАД") if state == State.SETTINGS else ""
 UI.text(c, Vector2(628, 352), hint, 8, Color(UI.WOOL, 0.8 * intro), 2)
 UI.text(c, Vector2(628, 16), "v0.1 · " + Settings.tr2("ДЕМО", "ДЕМО"), 8, Color(UI.WOOL, 0.6 * intro), 2)
