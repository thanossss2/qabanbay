extends Node2D

const Art = preload("res://scripts/level_art.gd")
const Sound = preload("res://scripts/audio.gd")
const FLOOR_Y := 550.0
const WORLD_END := 5300.0
const ARENA_START := 3900.0
const SPEED := 290.0
const GRAVITY := 1700.0
const BOAR_MAX_HP := 8
const SAVE_PATH := "user://level_one.cfg"
enum Phase { TITLE, INTRO, EXPLORE, ENCOUNTER, FIGHT, OUTRO, WON, LOST }

const INTRO := [
 ["Зайсан · начало XVIII века", "Молодой Ерасыл живёт в ауле у озера. Сегодня обычный день — пока к нему не прибегает пастух."],
 ["Пастух", "Ерасыл! Кабан напал на табун у реки. Лошади в опасности! Помоги нам!"],
 ["Ерасыл", "Уведите людей в аул. Я возьму копьё и найду табун."]
]
const OUTRO := [
 ["Табун спасён", "Опасность миновала. Лошади возвращаются к пастуху, а Ерасыл опускает копьё."],
 ["Пастух", "Ты не отступил, Ерасыл. Сегодня ты защитил наш аул. Мы запомним твою смелость."],
 ["Первое испытание", "Так начинается путь будущего Кабанбай батыра. Впереди — дорога к Аягозу. Но это уже следующая глава."]
]
const ROCKS := [Rect2(980, FLOOR_Y - 45, 90, 45), Rect2(1930, FLOOR_Y - 60, 100, 60), Rect2(2760, FLOOR_Y - 50, 110, 50)]
const HERBS := [4140.0, 5080.0]
const CHARMS := [Vector2(720, 495), Vector2(1025, 400), Vector2(1720, 495), Vector2(1980, 390), Vector2(2815, 400), Vector2(3440, 495)]

var phase := Phase.TITLE
var hero := Vector2(180, FLOOR_Y)
var vertical_speed := 0.0
var facing := 1.0
var hp := 5
var boar := Vector2(4680, FLOOR_Y)
var boar_hp := BOAR_MAX_HP
var boar_state := "approach"
var boar_timer := 0.0
var charge_direction := -1.0
var boar_facing := -1.0
var attack_timer := 0.0
var attack_cooldown := 0.0
var attack_landed := false
var dodge_timer := 0.0
var dodge_cooldown := 0.0
var invulnerable := 0.0
var camera_x := 0.0
var clock := 0.0
var elapsed := 0.0
var run_clock := 0.0
var hit_flash := 0.0
var shake := 0.0
var paused := false
var muted := false
var touch_actions: Dictionary = {}
var screen_touches: Dictionary = {}
var keys: Dictionary = {}
var previous: Dictionary = {}
var dialog_index := 0
var collected: Dictionary = {}
var herbs := [false, false]
var dummy_hp := 3
var checkpoint := false
var completed := false
var best_time := 0.0
var deaths := 0
var damage_taken := 0
var tutorial := {"move": false, "jump": false, "attack": false, "dodge": false}
var banner_text := ""
var banner_timer := 0.0
var particles: Array[Dictionary] = []
var qa_enabled := false
var art = Art.new()
var audio: Node
var ui: CanvasLayer
var hud: Label
var loot_label: Label
var objective: Label
var hint: Label
var boss_label: Label
var banner: Label
var panel: PanelContainer
var heading: Label
var body: Label
var primary: Button
var secondary: Button
var pause_button: Button
var sound_button: Button
var controls: Control
var action_buttons: Dictionary = {}

func _ready() -> void:
 qa_enabled = OS.has_feature("web") and OS.get_cmdline_user_args().has("--qa")
 texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 audio = Sound.new()
 add_child(audio)
 _load_progress()
 _build_ui()
 _title()

func _load_progress() -> void:
 var save := ConfigFile.new()
 if save.load(SAVE_PATH) == OK:
  completed = save.get_value("level1", "completed", false)
  best_time = save.get_value("level1", "best_time", 0.0)
  muted = save.get_value("settings", "muted", false)
 audio.enabled = not muted

func _save_progress() -> void:
 var save := ConfigFile.new()
 save.set_value("level1", "completed", completed)
 save.set_value("level1", "best_time", best_time)
 save.set_value("settings", "muted", muted)
 if save.save(SAVE_PATH) != OK:
  _notice("Не удалось сохранить прогресс. Играть можно продолжить.")

func _title() -> void:
 phase = Phase.TITLE
 _show_panel("ҚАБАНБАЙ", "ПЕРВОЕ ИСПЫТАНИЕ\n\nЗайсан · Казахская степь · начало XVIII века\n\nСпаси табун. Научись владеть копьём.\nСделай первый шаг на пути батыра." + ("\n\nГлава уже пройдена · лучший результат %s" % _time(best_time) if completed else ""), "Начать историю")
 _refresh_ui()

func _label(size: int, color := Color("f4e6bf")) -> Label:
 var label := Label.new()
 label.add_theme_font_size_override("font_size", size)
 label.add_theme_color_override("font_color", color)
 label.add_theme_color_override("font_shadow_color", Color("11232b"))
 label.add_theme_constant_override("shadow_offset_x", 2)
 label.add_theme_constant_override("shadow_offset_y", 2)
 label.mouse_filter = Control.MOUSE_FILTER_IGNORE
 return label

func _style(color: Color, border: Color) -> StyleBoxFlat:
 var style := StyleBoxFlat.new()
 style.bg_color = color
 style.border_color = border
 style.set_border_width_all(3)
 style.set_corner_radius_all(4)
 style.content_margin_left = 24
 style.content_margin_right = 24
 style.content_margin_top = 16
 style.content_margin_bottom = 16
 return style

func _button(text: String) -> Button:
 var button := Button.new()
 button.text = text
 button.focus_mode = Control.FOCUS_NONE
 button.add_theme_font_size_override("font_size", 22)
 button.add_theme_color_override("font_color", Color("f4e6bf"))
 button.add_theme_stylebox_override("normal", _style(Color("133d48"), Color("c79c53")))
 button.add_theme_stylebox_override("pressed", _style(Color("93682e"), Color("ffdda0")))
 button.add_theme_stylebox_override("hover", _style(Color("28616a"), Color("ffdda0")))
 return button

func _build_ui() -> void:
 ui = CanvasLayer.new()
 add_child(ui)
 var root := Control.new()
 root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 root.mouse_filter = Control.MOUSE_FILTER_IGNORE
 ui.add_child(root)
 hud = _label(22)
 hud.position = Vector2(25, 18)
 root.add_child(hud)
 loot_label = _label(22)
 loot_label.position = Vector2(350, 18)
 root.add_child(loot_label)
 objective = _label(23)
 objective.position = Vector2(25, 58)
 root.add_child(objective)
 hint = _label(18, Color("f5d793"))
 hint.position = Vector2(25, 96)
 root.add_child(hint)
 boss_label = _label(20, Color("ffcc96"))
 boss_label.position = Vector2(690, 22)
 root.add_child(boss_label)
 banner = _label(24, Color("ffe8a1"))
 banner.position = Vector2(300, 155)
 banner.size = Vector2(680, 60)
 banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 root.add_child(banner)
 pause_button = _button("II")
 pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
 pause_button.position = Vector2(-84, 18)
 pause_button.size = Vector2(60, 55)
 pause_button.pressed.connect(_toggle_pause)
 root.add_child(pause_button)
 sound_button = _button("M")
 sound_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
 sound_button.position = Vector2(-158, 18)
 sound_button.size = Vector2(60, 55)
 sound_button.pressed.connect(_toggle_sound)
 root.add_child(sound_button)
 controls = Control.new()
 controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
 root.add_child(controls)
 _add_action("left", "A / <", Vector2(30, -122), false)
 _add_action("right", "D / >", Vector2(144, -122), false)
 _add_action("jump", "ПРОБЕЛ", Vector2(-368, -122), true)
 _add_action("dodge", "K", Vector2(-250, -122), true)
 _add_action("attack", "J", Vector2(-132, -122), true)
 panel = PanelContainer.new()
 panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 panel.position = Vector2(-380, -265)
 panel.size = Vector2(760, 530)
 panel.add_theme_stylebox_override("panel", _style(Color("102c38f5"), Color("c79c53")))
 root.add_child(panel)
 var column := VBoxContainer.new()
 column.add_theme_constant_override("separation", 14)
 panel.add_child(column)
 heading = _label(36)
 heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 column.add_child(heading)
 body = _label(23)
 body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 body.custom_minimum_size = Vector2(700, 275)
 body.size_flags_vertical = Control.SIZE_EXPAND_FILL
 body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 column.add_child(body)
 primary = _button("Начать")
 primary.custom_minimum_size.y = 58
 primary.pressed.connect(_advance)
 column.add_child(primary)
 secondary = _button("Пропустить вступление")
 secondary.custom_minimum_size.y = 48
 secondary.pressed.connect(_secondary)
 column.add_child(secondary)

func _add_action(action: String, text: String, offset: Vector2, right_side: bool) -> void:
 var button := Button.new()
 button.focus_mode = Control.FOCUS_NONE
 button.icon = art.icon(action)
 button.expand_icon = true
 button.add_theme_constant_override("icon_max_width", 88)
 for state in ["normal", "hover", "pressed", "focus"]:
  button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
 button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT if right_side else Control.PRESET_BOTTOM_LEFT)
 button.position = offset
 button.size = Vector2(100, 100)
 button.button_down.connect(func(): touch_actions[action] = true)
 button.button_up.connect(func(): touch_actions[action] = false)
 controls.add_child(button)
 var caption := _label(14)
 caption.text = text
 caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 caption.position = Vector2(0, 96)
 caption.size.x = 100
 button.add_child(caption)
 action_buttons[action] = button

func _show_panel(title: String, text: String, action: String) -> void:
 _clear_input()
 heading.text = title
 body.text = text
 primary.text = action
 panel.show()
 secondary.visible = phase in [Phase.INTRO, Phase.WON, Phase.LOST] or paused
 secondary.text = "В главное меню" if phase in [Phase.WON, Phase.LOST] or paused else "Пропустить вступление"

func _advance() -> void:
 if paused:
  _toggle_pause()
 elif phase == Phase.TITLE:
  _restart(false)
  phase = Phase.INTRO
  dialog_index = 0
  _show_dialog(INTRO)
 elif phase == Phase.INTRO:
  dialog_index += 1
  if dialog_index < INTRO.size():
   _show_dialog(INTRO)
  else:
   phase = Phase.EXPLORE
   panel.hide()
   _notice("Иди к реке >  A / D или стрелки")
 elif phase == Phase.ENCOUNTER:
  phase = Phase.FIGHT
  boar_state = "approach"
  panel.hide()
 elif phase == Phase.OUTRO:
  dialog_index += 1
  if dialog_index < OUTRO.size():
   _show_dialog(OUTRO)
  else:
   phase = Phase.WON
   _show_results()
 elif phase in [Phase.WON, Phase.LOST]:
  _restart(phase == Phase.LOST)
 _refresh_ui()

func _secondary() -> void:
 if phase == Phase.INTRO:
  phase = Phase.EXPLORE
  panel.hide()
  _clear_input()
 elif paused or phase in [Phase.WON, Phase.LOST]:
  paused = false
  _clear_input()
  _title()
 _refresh_ui()

func _show_dialog(lines: Array) -> void:
 _show_panel(lines[dialog_index][0], lines[dialog_index][1], "В путь" if phase == Phase.INTRO and dialog_index == 2 else "Далее")

func _restart(at_encounter: bool) -> void:
 hero = Vector2(ARENA_START + 120 if at_encounter else 180, FLOOR_Y)
 boar = Vector2(4680, FLOOR_Y)
 hp = 5
 boar_hp = BOAR_MAX_HP
 boar_state = "approach"
 boar_timer = 0
 vertical_speed = 0
 facing = 1
 attack_timer = 0
 attack_cooldown = 0
 dodge_timer = 0
 dodge_cooldown = 0
 invulnerable = 0
 shake = 0
 hit_flash = 0
 if not at_encounter:
  collected.clear()
  herbs = [false, false]
  dummy_hp = 3
  checkpoint = false
  elapsed = 0
  deaths = 0
  damage_taken = 0
  tutorial = {"move": false, "jump": false, "attack": false, "dodge": false}
 particles.clear()
 phase = Phase.FIGHT if at_encounter else Phase.EXPLORE
 paused = false
 _clear_input()
 panel.hide()
 camera_x = clampf(hero.x - 430, 0, WORLD_END - 1280)
 _refresh_ui()

func _clear_input() -> void:
 touch_actions.clear()
 screen_touches.clear()
 keys.clear()
 previous.clear()

func _toggle_pause() -> void:
 if phase not in [Phase.EXPLORE, Phase.FIGHT]:
  return
 paused = not paused
 _clear_input()
 if paused:
  _show_panel("Привал", "Движение: A / D или стрелки\nПрыжок: пробел\nУдар копьём: J · Рывок: K\nПауза: Esc · Звук: M\n\nПерепрыгни атаку кабана.\nУдарь сбоку, пока он отдыхает.", "Продолжить")
 else:
  panel.hide()
 _refresh_ui()

func _toggle_sound() -> void:
 muted = not muted
 audio.enabled = not muted
 _save_progress()
 _refresh_ui()

func _notification(what: int) -> void:
 if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(panel) and not paused:
  _toggle_pause()

func _input(event: InputEvent) -> void:
 if event is InputEventScreenTouch or event is InputEventScreenDrag:
  screen_touches.erase(event.index)
  if not (event is InputEventScreenTouch and not event.pressed) and controls.visible:
   for action in action_buttons:
    if action_buttons[action].get_global_rect().has_point(event.position):
     screen_touches[event.index] = action
     break
 if event is InputEventKey:
  if event.echo:
   return
  if event.pressed:
   if event.keycode == KEY_ESCAPE:
    _toggle_pause()
   elif event.keycode == KEY_M:
    _toggle_sound()
   elif event.keycode == KEY_ENTER and panel.visible:
    _advance()
  if event.keycode in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT, KEY_SPACE, KEY_J, KEY_K]:
   keys[event.keycode] = event.pressed

func _held(action: String) -> bool:
 if screen_touches.values().has(action) or touch_actions.get(action, false):
  return true
 var bindings := {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "jump": [KEY_SPACE], "attack": [KEY_J], "dodge": [KEY_K]}
 for key in bindings[action]:
  if keys.get(key, false):
   return true
 return false

func _physics_process(delta: float) -> void:
 if not paused:
  clock += delta
  banner_timer = maxf(0, banner_timer - delta)
  if phase in [Phase.EXPLORE, Phase.FIGHT]:
   _tick(delta)
  elif phase == Phase.OUTRO:
   clock += delta
  _tick_particles(delta)
  shake = move_toward(shake, 0, delta * 35)
  hit_flash = maxf(0, hit_flash - delta)
 var target := clampf(hero.x - 430, 0, WORLD_END - 1280)
 camera_x = lerpf(camera_x, target, minf(1, delta * 8))
 _refresh_ui()
 if qa_enabled:
  var state := {"phase": Phase.keys()[phase], "x": hero.x, "y": hero.y, "hp": hp, "boar_x": boar.x, "boar_hp": boar_hp, "boar_state": boar_state, "boar_timer": boar_timer, "facing": facing, "collected": collected.size(), "paused": paused, "elapsed": elapsed, "completed": completed, "best_time": best_time}
  JavaScriptBridge.eval("window.__qabanbayState=" + JSON.stringify(state), true)
 queue_redraw()

func _tick(delta: float) -> void:
 elapsed += delta
 attack_timer = maxf(0, attack_timer - delta)
 attack_cooldown = maxf(0, attack_cooldown - delta)
 dodge_timer = maxf(0, dodge_timer - delta)
 dodge_cooldown = maxf(0, dodge_cooldown - delta)
 invulnerable = maxf(0, invulnerable - delta)
 var movement := float(_held("right")) - float(_held("left"))
 if movement != 0 and dodge_timer <= 0:
  facing = signf(movement)
  tutorial.move = true
  run_clock += delta
 if _held("jump") and not previous.get("jump", false) and hero.y >= FLOOR_Y:
  vertical_speed = -690
  tutorial.jump = true
  audio.play("jump")
 if _held("dodge") and not previous.get("dodge", false) and dodge_cooldown <= 0:
  dodge_timer = 0.24
  dodge_cooldown = 1.3
  invulnerable = maxf(invulnerable, 0.3)
  tutorial.dodge = true
  audio.play("spear")
 var old_x := hero.x
 hero.x += (facing * 720 if dodge_timer > 0 else movement * SPEED) * delta
 hero.x = clampf(hero.x, ARENA_START + 40 if phase == Phase.FIGHT else 50, WORLD_END - 80)
 for rock in ROCKS:
  if hero.y > rock.position.y + 8 and hero.x + 18 > rock.position.x and hero.x - 18 < rock.end.x:
   hero.x = old_x
 vertical_speed += GRAVITY * delta
 hero.y = minf(FLOOR_Y, hero.y + vertical_speed * delta)
 if hero.y >= FLOOR_Y:
  vertical_speed = 0
 if _held("attack") and attack_cooldown <= 0 and dodge_timer <= 0:
  _attack()
 for action in ["jump", "dodge"]:
  previous[action] = _held(action)
 _pickups()
 if hero.x > 3470 and not checkpoint:
  checkpoint = true
  _notice("Контрольная точка · здоровье восстановлено")
  hp = 5
  audio.play("pickup")
 if phase == Phase.EXPLORE and hero.x >= ARENA_START + 120:
  phase = Phase.ENCOUNTER
  _show_panel("Табун у реки", "Лошади мечутся у воды. Между ними и тропой стоит кабан.\n\nПеред броском он опускает голову.\nПерепрыгни или пройди сквозь атаку рывком.\nПока кабан переводит дух — бей копьём сбоку.\n\nКонтрольная точка сохранена на время игры.", "Защитить табун")
 if phase == Phase.FIGHT:
  _tick_boar(delta)

func _pickups() -> void:
 for i in range(CHARMS.size()):
  if not collected.has(i) and hero.distance_to(CHARMS[i] + Vector2(0, 45)) < 70:
   collected[i] = true
   _burst(CHARMS[i], Color("ffe193"), 10)
   audio.play("pickup")
 for i in range(2):
  if not herbs[i] and absf(hero.x - HERBS[i]) < 45 and hero.y > FLOOR_Y - 80 and hp < 5:
   herbs[i] = true
   hp = mini(5, hp + 2)
   _notice("Лекарственные травы · +2 здоровья")
   audio.play("pickup")

func _attack() -> void:
 attack_timer = 0.24
 attack_cooldown = 0.48
 tutorial.attack = true
 attack_landed = false
 audio.play("spear")
 if dummy_hp > 0 and absf(hero.x - 1410) < 160 and (1410 - hero.x) * facing > 0 and hero.y > FLOOR_Y - 90:
  dummy_hp -= 1
  attack_landed = true
  _burst(Vector2(1410, FLOOR_Y - 70), Color("cfb77a"), 9)
  audio.play("hit")
  if dummy_hp == 0:
   _notice("Отлично! Копьё готово к настоящему испытанию.")
 if phase == Phase.FIGHT and absf(boar.x - hero.x) < 175 and (boar.x - hero.x) * facing > 0 and hero.y > FLOOR_Y - 105:
  if boar_state != "recover":
   _notice("Не атакуй в лоб! Дождись конца рывка.")
   audio.play("hit")
   return
  boar_hp -= 1
  boar_state = "stagger"
  boar_timer = 0.45
  attack_landed = true
  hit_flash = 0.16
  shake = 4
  _burst(boar - Vector2(0, 60), Color("ffdb8f"), 12)
  audio.play("hit")
  if boar_hp <= 0:
   _win()

func _tick_boar(delta: float) -> void:
 boar_timer -= delta
 var enraged := boar_hp <= BOAR_MAX_HP / 2
 match boar_state:
  "approach":
   boar_facing = signf(hero.x - boar.x)
   boar.x = move_toward(boar.x, hero.x, 125 * delta)
   if absf(boar.x - hero.x) < 430:
    boar_state = "windup"
    boar_timer = 0.85 if enraged else 1.1
    charge_direction = signf(hero.x - boar.x)
  "windup":
   if boar_timer <= 0:
    boar_state = "charge"
    boar_timer = 0.85
    boar_facing = charge_direction
    audio.play("charge")
  "charge":
   boar.x += charge_direction * (640 if enraged else 560) * delta
   if boar_timer <= 0 or boar.x < ARENA_START + 70 or boar.x > WORLD_END - 100:
    boar.x = clampf(boar.x, ARENA_START + 70, WORLD_END - 100)
    boar_state = "recover"
    boar_timer = 1.65 if enraged else 1.9
  "recover", "stagger":
   if boar_timer <= 0:
    boar_state = "approach"
 if boar_state in ["charge", "approach"] and absf(hero.x - boar.x) < 75 and hero.y > FLOOR_Y - 85 and invulnerable <= 0:
  _hurt()

func _hurt() -> void:
 hp -= 1
 damage_taken += 1
 invulnerable = 1.4
 shake = 9
 audio.play("hurt")
 _burst(hero - Vector2(0, 55), Color("ef9269"), 12)
 var away := signf(hero.x - boar.x)
 if away == 0:
  away = -boar_facing
 hero.x = clampf(hero.x + away * 80, ARENA_START + 40, WORLD_END - 80)
 if hp <= 0:
  phase = Phase.LOST
  deaths += 1
  _show_panel("Поднимись, Ерасыл", "Кабан оказался сильнее — на этот раз.\n\nНе стой перед его броском. Перепрыгни или используй рывок K, а затем ударь копьём J.\n\nТы вернёшься к табуну с полным здоровьем.\nНайденные обереги останутся с тобой.", "Повторить бой")

func _win() -> void:
 phase = Phase.OUTRO
 boar_state = "down"
 dialog_index = 0
 completed = true
 if best_time <= 0 or elapsed < best_time:
  best_time = elapsed
 audio.play("win")
 _save_progress()
 _show_dialog(OUTRO)

func _show_results() -> void:
 var stars := 1 + int(collected.size() == CHARMS.size()) + int(deaths == 0)
 _show_panel("Глава I завершена", "Награды: %d из 3\n\nТабун спасён · первое испытание пройдено\nВремя: %s · Обереги: %d / 6\nПовторов боя: %d\n\nЗвёзды: спаси табун, найди все обереги,\nпройди без поражений.\n\nГлава II «Путь к Аягозу» — в разработке." % [stars, _time(elapsed), collected.size(), deaths], "Пройти ещё раз")

func _notice(text: String) -> void:
 banner_text = text
 banner_timer = 3.2

func _time(seconds: float) -> String:
 return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]

func _refresh_ui() -> void:
 var active := phase in [Phase.EXPLORE, Phase.FIGHT]
 hud.text = "ЕРАСЫЛ"
 loot_label.text = "Обереги: %d / 6" % collected.size()
 objective.text = "ГЛАВА I  /  Защити табун" if phase == Phase.FIGHT else "ГЛАВА I  /  Найди лошадей у реки >"
 if phase == Phase.FIGHT:
  hint.text = {"approach": "Держи дистанцию. Кабан готовится к броску.", "windup": "СЕЙЧАС БРОСОК! Прыжок — пробел · Рывок — K", "charge": "УКЛОНЯЙСЯ!", "recover": "АТАКУЙ СБОКУ! Копьё — J", "stagger": "Есть попадание! Отойди и приготовься к броску."}.get(boar_state, "")
 elif hero.x < 800:
  hint.text = "Движение: A / D или стрелки · собери золотые обереги"
 elif hero.x < 1200:
  hint.text = "Перепрыгни камень: пробел. Один прыжок — одно нажатие."
 elif hero.x < 1650:
  hint.text = "Потренируй копьё на мишени: J · 3 попадания"
 elif hero.x < 3100:
  hint.text = "Рывок: K · перезарядка 1,3 секунды · травы лечат при ранении"
 else:
  hint.text = "Следуй к табуну > Контрольная точка перед боем"
 boss_label.text = "КАБАН    %d / %d" % [maxi(0, boar_hp), BOAR_MAX_HP]
 controls.visible = active and not paused
 hud.visible = active
 loot_label.visible = active
 objective.visible = active
 hint.visible = active
 pause_button.visible = active
 sound_button.visible = active or phase == Phase.TITLE
 sound_button.text = "Mx" if muted else "M"
 boss_label.visible = phase == Phase.FIGHT
 banner.text = banner_text
 banner.visible = active and banner_timer > 0
 for action in action_buttons:
  var cooldown := dodge_cooldown if action == "dodge" else attack_cooldown if action == "attack" else 0.0
  action_buttons[action].modulate = Color(0.5, 0.6, 0.65, 0.6) if cooldown > 0 else Color(1, 0.85, 0.55) if _held(action) else Color.WHITE

func _burst(at: Vector2, color: Color, count: int) -> void:
 for i in range(count):
  var angle := TAU * i / count
  particles.append({"p": at, "v": Vector2(cos(angle), sin(angle)) * (65 + i * 13), "life": 0.45, "color": color})

func _tick_particles(delta: float) -> void:
 for i in range(particles.size() - 1, -1, -1):
  particles[i].life -= delta
  particles[i].p += particles[i].v * delta
  particles[i].v.y += 450 * delta
  if particles[i].life <= 0:
   particles.remove_at(i)

func _draw() -> void:
 var size := get_viewport_rect().size
 var offset := Vector2(sin(clock * 70), cos(clock * 53)) * shake
 draw_set_transform(offset)
 art.background(self, camera_x, size)
 for x in [160.0, 480.0]:
  art.prop(self, "yurt", Vector2(x - camera_x, FLOOR_Y), Vector2(280, 217))
 for x in [830.0, 2200.0, 3310.0, 5070.0]:
  art.prop(self, "tree", Vector2(x - camera_x, FLOOR_Y), Vector2(160, 247))
 art.sprite(self, "elder", Vector2(480 - camera_x, FLOOR_Y), 0.48)
 for x in [610.0, 1580.0, 3040.0, 3570.0]:
  art.prop(self, "reeds", Vector2(x - camera_x, FLOOR_Y), Vector2(65, 96))
 art.ground(self, camera_x, size.x, FLOOR_Y)
 for rock in ROCKS:
  art.prop(self, "rock", Vector2(rock.get_center().x - camera_x, FLOOR_Y), rock.size)
 if checkpoint:
  art.prop(self, "banner", Vector2(3520 - camera_x, FLOOR_Y), Vector2(55, 136))
 for i in range(CHARMS.size()):
  if not collected.has(i):
   var p: Vector2 = CHARMS[i] - Vector2(camera_x, 0) + Vector2(0, sin(clock * 3 + i) * 5)
   draw_colored_polygon(PackedVector2Array([p + Vector2(0, -13), p + Vector2(10, 0), p + Vector2(0, 13), p + Vector2(-10, 0)]), Color("fbe3a0"))
   draw_circle(p, 3, Color("ad7642"))
 for i in range(2):
  if not herbs[i]:
   var p := Vector2(HERBS[i] - camera_x, FLOOR_Y - 15)
   draw_line(p + Vector2(0, 8), p - Vector2(0, 20), Color("17483b"), 5)
   draw_circle(p + Vector2(-9, -7), 10, Color("82d260"))
   draw_circle(p + Vector2(9, -15), 10, Color("b7df74"))
 if dummy_hp > 0:
  var p := Vector2(1410 - camera_x, FLOOR_Y)
  draw_line(p, p - Vector2(0, 95), Color("725037"), 10)
  draw_circle(p - Vector2(0, 80), 28, Color("d2ac62"))
  draw_arc(p - Vector2(0, 80), 17, 0, TAU, 20, Color("9d4b3b"), 6)
  draw_circle(p - Vector2(0, 80), 5, Color("734538"))
 var escape := minf(650, dialog_index * 140 + clock * 5) if phase in [Phase.OUTRO, Phase.WON] else 0.0
 for i in range(3):
  art.sprite(self, "horse", Vector2(4840 + i * 145 + escape - camera_x, FLOOR_Y), 0.53)
 _draw_hero(hero - Vector2(camera_x, 0))
 _draw_boar(boar - Vector2(camera_x, 0))
 for particle in particles:
  var p: Vector2 = particle.p - Vector2(camera_x, 0)
  draw_rect(Rect2(p, Vector2(5, 5)), particle.color)
 draw_set_transform(Vector2.ZERO)
 draw_rect(Rect2(0, 0, size.x, 142), Color(0.03, 0.1, 0.14, 0.76))
 draw_rect(Rect2(0, 140, size.x, 3), Color("b68c46"))
 if phase in [Phase.EXPLORE, Phase.FIGHT]:
  for i in range(5):
   art.prop(self, "heart" if i < hp else "empty_heart", Vector2(171 + i * 29, 42), Vector2(25, 24))
 if phase == Phase.FIGHT:
  draw_rect(Rect2(690, 55, 220, 12), Color("452f2a"))
  draw_rect(Rect2(690, 55, 220.0 * maxi(0, boar_hp) / BOAR_MAX_HP, 12), Color("d7844e"))
 draw_rect(Rect2(0, 584, size.x, maxf(0, size.y - 584)), Color(0.02, 0.09, 0.12, 0.65))
 if phase not in [Phase.EXPLORE, Phase.FIGHT] or paused:
  draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.07, 0.1, 0.38))

func _draw_hero(p: Vector2) -> void:
 if invulnerable > 0 and int(clock * 18) % 2 == 0:
  return
 _shadow(p, 37)
 var pose := "idle"
 if dodge_timer > 0:
  pose = "dodge"
 elif attack_timer > 0:
  pose = "attack"
 elif hero.y < FLOOR_Y - 3:
  pose = "jump"
 elif (_held("left") or _held("right")) and not paused and phase in [Phase.EXPLORE, Phase.FIGHT]:
  pose = "run0" if int(run_clock * 10) % 2 == 0 else "run1"
 art.sprite(self, pose, p, 0.56, facing)

func _draw_boar(p: Vector2) -> void:
 _shadow(p, 60)
 var pose := "boar_idle"
 if boar_hp <= 0:
  pose = "boar_down"
 elif hit_flash > 0:
  pose = "boar_hurt"
 elif boar_state == "charge":
  pose = "boar_charge"
 var tint := Color("ffb9a0") if boar_state == "windup" else Color.WHITE
 var bob := sin(clock * 30) * 3 if boar_state == "charge" else 0.0
 art.sprite(self, pose, p + Vector2(0, bob), 0.85, -boar_facing, tint)
 if boar_state == "windup" and phase == Phase.FIGHT:
  draw_line(p + Vector2(0, -182), p + Vector2(0, -162), Color("ffdc77"), 7)
  draw_rect(Rect2(p + Vector2(-3, -153), Vector2(7, 7)), Color("ffdc77"))
  draw_line(p + Vector2(boar_facing * 40, 0), p + Vector2(boar_facing * 270, 0), Color(1, 0.4, 0.2, 0.5), 5)
 if boar_state == "recover" and phase == Phase.FIGHT:
  for i in range(3):
   draw_circle(p + Vector2(-15 + i * 15, -158 + sin(clock * 6 + i) * 5), 4, Color("ffe5a5"))

func _shadow(p: Vector2, width: float) -> void:
 var points := PackedVector2Array()
 for i in range(20):
  var a := TAU * i / 20
  points.append(p + Vector2(cos(a) * width, sin(a) * 7 + 3))
 draw_colored_polygon(points, Color(0.03, 0.05, 0.03, 0.24))
