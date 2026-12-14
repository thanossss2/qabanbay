extends Node2D
## Journey map. The painted steppe is pixelated onto the same 640×360 grid
## as the sprites, framed like a syrmak rug. The batyr rides between chapter
## stones along a trail of hoof prints; lands not yet reached sleep under
## clouds. A felt card tells the chosen chapter's story.
const SAVE_PATH := "user://steppe_sand_campaign.cfg"
const SCENES := ["main", "level_two", "level_three", "level_four", "level_five"]
const Chapters = preload("res://scripts/chapter_data.gd")
const UI = preload("res://scripts/ui/pixel_ui.gd")
const Settings = preload("res://scripts/settings.gd")
const Cast = preload("res://scripts/cast_motion.gd")
const ROMAN := ["I", "II", "III", "IV", "V"]
## Chapter stones sit on the clearings of the painted map (canvas pixels).
const NODES := [Vector2(144, 147), Vector2(79, 280), Vector2(290, 236), Vector2(454, 166), Vector2(560, 80)]
## Map text in Kazakh; the Russian comes from chapter_data.gd.
const KK := [
 ["Алғашқы сынақ", "Зайсан", "Үйірді жабайы қабандардан құтқар."],
 ["Аягөзге жол", "Ауылдан Аягөзге дейін", "Аягөз бойымен атпен жүріп, жау барлаушыларын өткелден ығыстыр."],
 ["Арсланмен жекпе-жек", "Аягөз жағасы", "Арсланмен атпен жекпе-жекке шық. Алдымен садақ, сосын найза."],
 ["Жасақ шабуылы", "Аягөз жазығы", "Жотадан түсіп, жаяу күзетті айналып өт. Ашық беткейде садақшыларды бақыла."],
 ["Күшейіп ораламыз", "Аягөз · екінші күн", "Жәнібек саған ат іздеп жүргенде, жасақтың шегінуін қорға."],
]
const CARD := Rect2(352, 240, 280, 106)

var completed: Array[bool] = []
var best_times: Array[float] = []
var unlocked_count := 1
var developer_mode := false
var selected := 0
var clock := 0.0
var track := 0.0 # rider position along the trail, in chapter units
var facing := 1.0
var trail: Array[PackedVector2Array] = []
var canvas: Node2D
var actors: Node2D
var overlay: Node2D
var map_art: ImageTexture
var sound: Node
var fade := 1.0
var leaving := ""
var loading_chapter := false

func _ready() -> void:
 Settings.ensure_loaded()
 reload_progress()
 track = float(selected)
 for i in range(4):
  trail.append(_curve(NODES[i], NODES[i + 1], -26.0 if i % 2 == 0 else 22.0))
 canvas = UI.make_canvas(self)
 canvas.draw.connect(_paint_map)
 actors = Node2D.new()
 actors.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
 canvas.add_child(actors)
 actors.draw.connect(_paint_rider)
 overlay = Node2D.new()
 canvas.add_child(overlay)
 overlay.draw.connect(_paint_ui)
 map_art = UI.pixelate("res://art/animation/journey-map.png", Rect2(20, 60, 1496, 841), Vector2i(640, 360))
 var save := ConfigFile.new()
 save.load(SAVE_PATH)
 sound = preload("res://scripts/audio.gd").new()
 add_child(sound)
 sound.set_chapter(1)
 sound.enabled = not bool(save.get_value("settings", "muted", false))
 var notified := int(save.get_value("settings", "notified_chapter", 1))
 if unlocked_count > notified:
  sound.play("unlock")
  save.set_value("settings", "notified_chapter", unlocked_count)
  save.save(SAVE_PATH)

## Chapters playable in the web demo (both open, for playtesting).
const DEMO_CHAPTERS := 2

static func demo() -> bool:
 return OS.has_feature("level1_only")

func reload_progress() -> void:
 Chapters.import_first_trial()
 completed.clear()
 best_times.clear()
 var save := ConfigFile.new()
 save.load(SAVE_PATH)
 developer_mode = bool(save.get_value("settings", "developer_mode", false)) and not demo()
 for i in range(5):
  completed.append(bool(save.get_value("level%d" % (i + 1), "completed", false)))
  best_times.append(float(save.get_value("level%d" % (i + 1), "best_time", 0.0)))
 unlocked_count = 1
 for i in range(4):
  if not completed[i]:
   break
  unlocked_count = i + 2
 selected = mini(4, unlocked_count - 1)

func can_launch(chapter_index: int) -> bool:
 if demo():
  return chapter_index >= 0 and chapter_index < DEMO_CHAPTERS
 return chapter_index >= 0 and chapter_index < 5 and (developer_mode or chapter_index < unlocked_count)

func _revealed(i: int) -> bool:
 return can_launch(i)

func _title_of(i: int) -> String:
 return KK[i][0] if Settings.kazakh() else Chapters.CHAPTERS[i].title

func _place_of(i: int) -> String:
 return KK[i][1] if Settings.kazakh() else Chapters.CHAPTERS[i].place

func _hook_of(i: int) -> String:
 return KK[i][2] if Settings.kazakh() else Chapters.CHAPTERS[i].hook

# --- input -------------------------------------------------------------

func _select(index: int) -> void:
 index = clampi(index, 0, 4)
 if index != selected:
  selected = index
  sound.play("hoof")

func _input(event: InputEvent) -> void:
 if loading_chapter or leaving != "":
  return
 if event is InputEventKey and event.pressed and not event.echo:
  var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
  if key in [KEY_RIGHT, KEY_D, KEY_UP, KEY_W]:
   _select(selected + 1)
  elif key in [KEY_LEFT, KEY_A, KEY_DOWN, KEY_S]:
   _select(selected - 1)
  elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
   _launch()
  elif key in [KEY_ESCAPE, KEY_BACKSPACE]:
   _to_menu()
  elif key == KEY_F2 and not demo():
   _toggle_developer_mode()
 elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
  var p: Vector2 = event.position / 2.0
  for i in range(5):
   if p.distance_to(NODES[i]) < 16.0:
    if i == selected:
     _launch()
    else:
     _select(i)
    return
  if _launch_rect().has_point(p):
   _launch()
  elif Rect2(8, 330, 90, 22).has_point(p):
   _to_menu()
 elif event is InputEventJoypadButton and event.pressed:
  match event.button_index:
   JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP: _select(selected + 1)
   JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN: _select(selected - 1)
   JOY_BUTTON_A: _launch()
   JOY_BUTTON_B: _to_menu()

func _toggle_developer_mode() -> void:
 developer_mode = not developer_mode
 var save := ConfigFile.new()
 save.load(SAVE_PATH)
 save.set_value("settings", "developer_mode", developer_mode)
 save.save(SAVE_PATH)

func _to_menu() -> void:
 sound.play("dodge")
 leaving = "res://scenes/main_menu.tscn"

func _launch_rect() -> Rect2:
 return Rect2(CARD.position.x + 12, CARD.end.y - 24, CARD.size.x - 24, 16)

func _launch() -> void:
 if loading_chapter or not can_launch(selected):
  if not can_launch(selected):
   sound.play("hurt")
  return
 # Enter while riding skips the rest of the ride.
 track = float(selected)
 loading_chapter = true
 sound.play("spear")
 var path := "res://scenes/%s.tscn" % SCENES[selected]
 var layer := CanvasLayer.new()
 layer.layer = 30
 add_child(layer)
 var loading := preload("res://scripts/ui/chapter_loading.gd").new()
 loading.chapter_index = selected
 loading.chapter_title = preload("res://scripts/kazakh.gd").t(Chapters.CHAPTERS[selected].title) if selected == 0 else Chapters.CHAPTERS[selected].title
 loading.tip = [
  Settings.tr2("Ұзын жарықтан секіру үшін жиектен итеріл.", "Отталкивайся от края, чтобы перепрыгнуть широкую трещину."),
  Settings.tr2("Шауып өту үшін джойстикті шетке дейін тарт.", "Отведи джойстик к краю, чтобы перейти на галоп."),
  "Пропусти стрелу и перепрыгни встречного всадника.",
  "Подойди к лучнику после того, как он выпустит стрелу.",
  "Особый удар клинком готов снова через четыре секунды."
 ][selected]
 layer.add_child(loading)
 loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var tree := get_tree()
 await tree.process_frame
 var chapter_scene: PackedScene
 if OS.has_feature("web"):
  loading.ratio = -1.0
  await tree.create_timer(0.65).timeout
  chapter_scene = load(path) as PackedScene
 elif ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
  var started := Time.get_ticks_msec()
  var progress := []
  var status := ResourceLoader.load_threaded_get_status(path, progress)
  while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
   loading.ratio = progress[0] if not progress.is_empty() else 0.0
   await tree.process_frame
   status = ResourceLoader.load_threaded_get_status(path, progress)
  if status == ResourceLoader.THREAD_LOAD_LOADED:
   chapter_scene = ResourceLoader.load_threaded_get(path) as PackedScene
  var wait_time := 0.65 - (Time.get_ticks_msec() - started) / 1000.0
  if wait_time > 0.0:
   loading.ratio = 1.0 if chapter_scene else 0.0
   await tree.create_timer(wait_time).timeout
 if chapter_scene and tree.change_scene_to_packed(chapter_scene) == OK:
  return
 layer.queue_free()
 loading_chapter = false

# --- motion ------------------------------------------------------------

func _process(delta: float) -> void:
 clock += delta
 if leaving != "":
  fade = minf(1.0, fade + delta * 2.5)
  if fade >= 1.0:
   set_process(false)
   get_tree().change_scene_to_file(leaving)
 else:
  fade = maxf(0.0, fade - delta * 1.6)
 # Ride along the trail at a steady pace, segment by segment.
 if absf(track - selected) > 0.001:
  var segment := clampi(floori(minf(track, selected - 0.0001) if selected > track else maxf(track - 0.0001, selected)), 0, 3)
  var length := _length(trail[segment])
  var step := delta * 120.0 / maxf(length, 1.0)
  var before := _point(track)
  track = move_toward(track, float(selected), step)
  var after := _point(track)
  if absf(after.x - before.x) > 0.01:
   facing = signf(after.x - before.x)
  if int(clock * 6.0) != int((clock - delta) * 6.0):
   sound.play("hoof")
 canvas.queue_redraw()
 actors.queue_redraw()
 overlay.queue_redraw()

func _curve(a: Vector2, b: Vector2, bend: float) -> PackedVector2Array:
 var points := PackedVector2Array()
 var side := (b - a).normalized().orthogonal() * bend
 for i in range(41):
  var t := i / 40.0
  points.append(a.lerp(b, t) + side * sin(t * PI))
 return points

func _length(points: PackedVector2Array) -> float:
 var total := 0.0
 for i in range(1, points.size()):
  total += points[i].distance_to(points[i - 1])
 return total

func _point(at: float) -> Vector2:
 var segment := clampi(floori(at), 0, 3)
 var local := clampf(at - segment, 0.0, 1.0)
 var points := trail[segment]
 var f := local * (points.size() - 1)
 var i := mini(floori(f), points.size() - 2)
 return points[i].lerp(points[i + 1], f - i)

func _moving() -> bool:
 return absf(track - selected) > 0.001

# --- drawing -----------------------------------------------------------

func _paint_map() -> void:
 var c := canvas
 c.draw_texture(map_art, Vector2.ZERO)
 # Warm evening wash and a soft vignette pull the art toward the game palette.
 c.draw_rect(Rect2(0, 0, 640, 360), Color(0.95, 0.6, 0.3, 0.07))
 for i in range(10):
  var a := 0.035 * (10 - i)
  c.draw_rect(Rect2(i * 3, 0, 3, 360), Color(0.1, 0.05, 0.03, a))
  c.draw_rect(Rect2(637 - i * 3, 0, 3, 360), Color(0.1, 0.05, 0.03, a))
 # Hoof-print trail: bright where the batyr has ridden, faint ahead.
 for s in range(trail.size()):
  var opened := can_launch(s + 1)
  var points := trail[s]
  var travelled := 0.0
  var next_mark := 3.0
  for i in range(1, points.size()):
   var a: Vector2 = points[i - 1]
   var b: Vector2 = points[i]
   var d := a.distance_to(b)
   while next_mark <= travelled + d:
    var p := a.lerp(b, (next_mark - travelled) / d)
    var side := (b - a).normalized().orthogonal() * (1.5 if int(next_mark / 7.0) % 2 == 0 else -1.5)
    var q := (p + side).round()
    if opened:
     c.draw_rect(Rect2(q + Vector2(0, 1), Vector2(2, 2)), Color(0.15, 0.08, 0.04, 0.45))
     c.draw_rect(Rect2(q, Vector2(2, 2)), Color("fff1c8"))
    else:
     c.draw_rect(Rect2(q, Vector2(2, 2)), Color(0.2, 0.12, 0.06, 0.35))
    next_mark += 7.0
   travelled += d
 for i in range(5):
  if _revealed(i):
   _node(c, i)
 # Clouds over lands the batyr has not reached yet.
 for i in range(5):
  if not _revealed(i):
   var drift := sin(clock * 0.4 + i * 1.7) * 6.0
   var base: Vector2 = NODES[i]
   UI.cloud(c, base + Vector2(-24 + drift, -10), 1.0, Color(0.97, 0.94, 0.88, 0.93))
   UI.cloud(c, base + Vector2(20 - drift, 6), 0.85, Color(0.95, 0.92, 0.86, 0.93))
   UI.cloud(c, base + Vector2(-2 + drift * 0.5, 16), 0.7, Color(0.99, 0.97, 0.92, 0.95))

func _node(c: CanvasItem, i: int) -> void:
 var p: Vector2 = NODES[i]
 var open := can_launch(i)
 var on := i == selected
 UI.disc(c, p + Vector2(0, 3), 12, Color(0.1, 0.05, 0.02, 0.4))
 if on:
  var pulse := 15.0 + roundf(sin(clock * 4.0))
  for k in range(16):
   var a := TAU * k / 16.0 + clock * 0.6
   c.draw_rect(Rect2((p + Vector2(cos(a), sin(a) * 0.8) * pulse).round(), Vector2(2, 2)), UI.GOLD)
 UI.disc(c, p, 12, UI.INK)
 UI.disc(c, p, 11, UI.GOLD if open else Color("8d8a80"))
 UI.disc(c, p, 9, UI.FELT if open else Color("4c4a46"))
 UI.ring(c, p, 9, UI.FELT_DARK if open else Color("3a3835"))
 if open:
  UI.text(c, p + Vector2(0, 4), ROMAN[i], 8, UI.WOOL, 1)
 else:
  UI.bitmap(c, p - Vector2(3, 3), UI.LOCK, Color("b8b4a8"))
 if completed[i] and open:
  UI.bitmap(c, p + Vector2(6, -14), UI.TUMAR, UI.INK)
  UI.bitmap(c, p + Vector2(5, -15), UI.TUMAR, UI.GOLD)

func _paint_rider() -> void:
 var p := _point(track) + Vector2(0, 2)
 var moving := _moving()
 var row := 0 if moving else 4
 var phase := clock * (6.0 if moving else 1.6)
 Cast.paint(actors, "batyr-ride", row, phase, p.round(), facing, 0.3)

func _paint_ui() -> void:
 var c := overlay
 # Selected chapter name on a small felt tag under its stone.
 if not _moving():
  var name := _title_of(selected).to_upper() if _revealed(selected) else Settings.tr2("ЖАҚЫНДА", "СКОРО") if demo() else Settings.tr2("ЖАБЫҚ", "ЗАКРЫТО")
  var w := UI.width(name) + 14
  var at: Vector2 = NODES[selected] + Vector2(-w * 0.5, 16)
  at.x = clampf(at.x, 10, 630 - w)
  var tag := Rect2(at.round(), Vector2(w, 14))
  c.draw_rect(Rect2(tag.position + Vector2(0, 2), tag.size), Color(0, 0, 0, 0.35))
  c.draw_rect(tag, UI.INK)
  c.draw_rect(tag.grow(-1), UI.FELT)
  c.draw_rect(Rect2(tag.position + Vector2(1, 1), Vector2(w - 2, 1)), UI.FELT.lightened(0.25))
  UI.text(c, tag.position + Vector2(7, 11), name, 8, UI.WOOL)
 _frame(c)
 _header(c)
 _card(c)
 UI.keycap(c, Vector2(12, 334), "ESC")
 UI.text(c, Vector2(46, 344), Settings.tr2("МӘЗІР", "МЕНЮ"), 8, UI.WOOL)
 if developer_mode:
  UI.text(c, Vector2(320, 24), "DEV · F2", 8, Color("ff9a7a"), 1)
 if fade > 0.0:
  c.draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.015, 0.03, fade))

## Rug border: ornament bands top and bottom, felt strips at the sides.
func _frame(c: CanvasItem) -> void:
 UI.band(c, Rect2(0, 0, 640, 9))
 UI.band(c, Rect2(0, 351, 640, 9))
 c.draw_rect(Rect2(0, 9, 4, 342), UI.INK)
 c.draw_rect(Rect2(1, 9, 2, 342), UI.FELT)
 c.draw_rect(Rect2(636, 9, 4, 342), UI.INK)
 c.draw_rect(Rect2(637, 9, 2, 342), UI.FELT)

func _header(c: CanvasItem) -> void:
 UI.outlined(c, Vector2(14, 34), "БАТЫРЛАР ЖОЛЫ", 16, UI.GOLD, UI.INK, Color(0, 0, 0, 0), 0)
 UI.text(c, Vector2(16, 48), Settings.tr2("ЖОРЫҚ КАРТАСЫ", "КАРТА ПОХОДА"), 8, UI.WOOL)
 var done := 0
 for value in completed:
  if value:
   done += 1
 for i in range(5):
  var at := Vector2(536 + i * 18, 18)
  UI.bitmap(c, at + Vector2(1, 1), UI.TUMAR, UI.INK, 2)
  UI.bitmap(c, at, UI.TUMAR, UI.GOLD if completed[i] else Color(1, 1, 1, 0.35), 2)
 UI.text(c, Vector2(626, 46), "%d / 5" % done, 8, UI.WOOL, 2)

func _card(c: CanvasItem) -> void:
 var r := CARD
 UI.plaque(c, r, UI.INDIGO, UI.GOLD)
 var x := r.position.x + 12
 var y := r.position.y + 18
 var open := can_launch(selected)
 var chapter := Settings.tr2("%s ТАРАУ", "ГЛАВА %s") % ROMAN[selected]
 var line := chapter + " · " + _place_of(selected).to_upper()
 if UI.width(line) > r.size.x - 24:
  line = ROMAN[selected] + " · " + _place_of(selected).to_upper()
 UI.text(c, Vector2(x, y), line, 8, UI.GOLD)
 var title := _title_of(selected).to_upper()
 var size := 16 if UI.width(title, 16) <= r.size.x - 24 else 8
 UI.text(c, Vector2(x, y + 20), title, size, UI.WOOL)
 UI.wrapped(c, Vector2(x, y + 36), _hook_of(selected), r.size.x - 24, 8, Color("c9c1ae"))
 var status := ""
 var status_color := UI.GOLD
 if not open:
  status = Settings.tr2("ЖАЛҒАСЫ ЖАҚЫНДА", "ПРОДОЛЖЕНИЕ СКОРО") if demo() else Settings.tr2("АЛДЫМЕН %s ТАРАУДЫ ӨТ", "СНАЧАЛА ПРОЙДИ ГЛАВУ %s") % ROMAN[maxi(0, selected - 1)]
  status_color = UI.MUTED
 elif completed[selected]:
  var best := best_times[selected]
  status = Settings.tr2("ӨТІЛДІ", "ПРОЙДЕНО") + ("  ·  %d:%02d" % [int(best) / 60, int(best) % 60] if best > 0.0 else "")
 var b := _launch_rect()
 if status != "":
  UI.text(c, Vector2(x, b.position.y - 4), status, 8, status_color)
 if open:
  var label := Settings.tr2("ҚАЙТА ӨТУ", "ПРОЙТИ СНОВА") if completed[selected] else Settings.tr2("ЖОРЫҚҚА АТТАН", "В ПОХОД")
  var w := UI.keycap(c, Vector2(x, b.position.y + 2), "ENTER")
  var pulse := 0.75 + 0.25 * sin(clock * 4.0)
  UI.text(c, Vector2(x + w + 6, b.position.y + 12), label, 8, Color(UI.GOLD, pulse))
