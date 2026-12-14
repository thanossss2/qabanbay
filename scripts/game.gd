extends Node2D

const Chapters = preload("res://scripts/chapter_data.gd")
const Land = preload("res://scripts/landform.gd")
@export_range(1, 5) var chapter_number: int = 1
var stage: Dictionary = {}
var route_rocks: Array = []
var yurt_spans: Array[Vector2] = []
var route_charms: Array = []
var route_supplies: Array = []
var collected_supplies: Dictionary = {}
var boss_max_hp := 5
var heal_timer := 0.0
var footstep_timer := 0.0
var boss_chain := 0
var boss_attack_start := 0.0
var boss_attack_target := 0.0
var boss_combo_left := 0
var route_platforms: Array = []
var route_gaps: Array = []
var grounded := true
var landing_timer := 0.0
var swing_hits: Dictionary = {}
var attack_buffer := 0.0
var npc_passed := false
var npc_bubble: PanelContainer
var npc_text: Label
var attack_count := 0
## Super attack is earned by confirmed normal hits, not by elapsed time.
var super_charge_hits := 0
const SUPER_REQUIRED_HITS := 11
## Chapter I melee in the spirit of side-scrolling brawlers: a three-swing
## combo with hitstop (the whole scene freezes for a few frames on impact),
## hitstun and pushback, and a launching finisher.
## time: swing length; active: hit window as a share of the swing;
## lunge: forward step speed; stop: hitstop on impact; push / stun: reaction.
const COMBO := [
 {"time":0.25, "damage":1, "active":Vector2(0.26, 0.62), "lunge":95.0, "stop":0.065, "push":150.0, "stun":0.42, "shake":3.0, "launch":false},
 {"time":0.25, "damage":1, "active":Vector2(0.24, 0.60), "lunge":120.0, "stop":0.075, "push":180.0, "stun":0.46, "shake":3.5, "launch":false},
 {"time":0.42, "damage":2, "active":Vector2(0.38, 0.66), "lunge":230.0, "stop":0.14, "push":430.0, "stun":0.9, "shake":9.0, "launch":true},
]
const COMBO_WINDOW := 0.38
var hitstop := 0.0
var combo_step := 0
var combo_window := 0.0
var attack_length := 0.30
var hurt_push := 0.0
var hurt_from_x := 0.0
## While a reed ambush or a fight holds the hero, x stays inside this span.
var arena_lock := Vector2.ZERO
var boss_stun_wall := 0.0
var training_stage := 0
var lesson_open := false
var lesson_target := "right"
var lesson_arrow: Line2D
var lesson_hint:Label
var run_distance := 0.0
@export var herd_tracks := PackedFloat32Array([2770, 5451, 10473, 14088])
const HERD_CLUES := ["У камышей свежие следы. Табун прошёл вдоль берега.", "Следы сбились в кучу. Кто-то спугнул лошадей.", "Рядом с копытами видны следы кабана.", "Слышно ржание. Табун уже близко!"]
var found_tracks := {}

const Art = preload("res://scripts/level_art.gd")
const Sound = preload("res://scripts/audio.gd")
const AttackButton = preload("res://scripts/ui/attack_button.gd")
const ChapterPresentation = preload("res://scripts/chapter_presentation.gd")
const MAX_HP := 7
const FLOOR_Y := 550.0
var WORLD_END := 72000.0
var ARENA_START := 70000.0
const SPEED := 185.0
const RUN_SPEED := 265.0
var stride_moving := false
var camera_y := 0.0
var drink_time := 0.0
var drink_heal := 0
var super_delay := 0.0
var elder_intro := 0.0
var horse_event := -1.0
var horse_fled := false
var herd_contact_at := -1.0
var charge_speed := 0.0
const HERD_OFFSETS := [0.0,238.0,491.0]
const HERD_LEAD := 465.0
const HERD_CONTACT := 153.0
var victory_timer := -1.0
var victory_line := ""
const SPEAR_SET := 0.38
const SPEAR_CONTACT := 0.68
const SPEAR_RELEASE := 0.88
var finish_start_x := 0.0
var finish_contact_x := 0.0
var route_depths: Array = []
var checkpoint_x := 180.0
var checkpoint_y := 550.0
var exploration:Node2D
const GRAVITY := 1700.0
const FOOT_JUMP := 535.0
const HORSE_JUMP := 590.0
const CAVE_JUMP := 510.0
const MELEE_WINDUP := 0.31
const BOW_WINDUP := 0.42
const REENGAGE_FACTOR := 50.0
const BOAR_MAX_HP := 5
const SAVE_PATH := Chapters.SAVE_PATH
enum Phase { TITLE, INTRO, EXPLORE, ENCOUNTER, FIGHT, OUTRO, WON, LOST, CINEMATIC }

const Kazakh = preload("res://scripts/kazakh.gd")
## Chapter I is told in Kazakh; the Russian lines stay as the source text.
const INTRO := Kazakh.INTRO
const INTRO_RU := [
 ["Зайсан · начало XVIII века", "Утро на берегу Зайсана. Ерасыл складывает у юрты последние поленья, когда со стороны пастбища доносится крик."],
 ["Пастух", "Ерасыл, к табуну вышел кабан! Лошади жмутся к воде. Один я их не уведу."],
 ["Ерасыл", "Отведи людей в аул. Я пойду по следам и выведу лошадей на тропу."]
]
const OUTRO := Kazakh.OUTRO
const OUTRO_RU := [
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
var hp := MAX_HP
var boar := Vector2(4680, FLOOR_Y)
var boar_hp := BOAR_MAX_HP
var boar_stride:=0.0
var boar_state := "approach"
var boar_timer := 0.0
var charge_direction := -1.0
var boar_facing := -1.0
var attack_timer := 0.0
var attack_cooldown := 0.0
var super_timer := 0.0
const SUPER_EFFECT_TIME := 0.48
const SUPER_DAMAGE := 5
var empowered := false
var super_used := false
const SUPER_RECOVERY := 4.0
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
var defeated_enemies: Dictionary = {}
var herbs := [false, false]
var dive_previous_y:=0.0
var elder_started_at:=-1.0
var air_kick:=false
var dummy_hp := 3
var checkpoint := false
var completed := false
var best_time := 0.0
var deaths := 0
var damage_taken := 0
var tutorial := {"move": false, "jump": false, "attack": false, "run": false}
var banner_text := ""
var banner_shown := "" # last notice laid out on the plaque
var banner_timer := 0.0
var particles: Array[Dictionary] = []
var qa_enabled := false
var art = Art.new()
const CharacterFrames = preload("res://scripts/character_frames.gd")
var character_frames := CharacterFrames.new()
var defeated_at := 0.0
var death_at:=-1.0
var audio: Node
var ui: CanvasLayer
var hud: Label
var stick := preload("res://scripts/ui/trail_stick.gd").new()
var rival_hud: Control
var fight_call: Label
var countdown := 0.0
var lens := 1.0
var player_hud: Control
var chapter_banner: Control
var loot_label: Label
var objective: Label
var hint: Label
var boss_label: Label
var banner: Label
var panel: PanelContainer
var heading: Label
var body: RichTextLabel
var primary: Button
var secondary: Button
var pause_button: Button
var sound_button: Button
var controls: Control
var action_buttons: Dictionary = {}
var chapter_screen: Control

func _ready() -> void:
 qa_enabled = OS.has_feature("web") and OS.get_cmdline_user_args().has("--qa")
 preload("res://scripts/settings.gd").ensure_loaded()
 stage = Chapters.stage(chapter_number)
 character_frames.hero_age=chapter_number
 # Authored scene nodes are the source of truth when an editable Layout exists.
 # Script-only fixtures and older scenes keep the original chapter defaults.
 var layout := get_node_or_null("Layout")
 if layout != null and layout.has_method("data"):
  stage.merge(layout.data(), true)
 WORLD_END = float(stage.get("world_end",WORLD_END))
 ARENA_START = float(stage.get("arena_start",ARENA_START))
 route_depths = Land.covered_trail(stage.get("ravines",[]),stage.get("doors",[]))
 route_rocks = stage.get("rocks", ROCKS).duplicate()
 yurt_spans = Land.yurt_clearance(stage.get("decor",[]),stage.get("doors",[]))
 route_platforms = stage.platforms.duplicate()
 route_gaps = stage.gaps.duplicate()
 route_charms = CHARMS.duplicate()
 if chapter_number > 1:
  route_charms = [Vector2(550,495), Vector2(850,380), Vector2(1650,495), Vector2(2300,380), Vector2(2850,380), Vector2(3650,495)]
 route_charms = stage.get("charms", route_charms).duplicate()
 route_supplies = stage.get("supplies", [])
 for i in range(route_charms.size()):
  route_charms[i] = preload("res://scripts/landform.gd").collectible_position(route_charms[i], route_platforms, route_depths)
 for name in ["yurt","grass_tuft","rock","heart","empty_heart","practice_dummy","secret_door","kumys"]:
  art._asset(name)
 CharacterFrames.Cast.sheet(CharacterFrames.Cast.hero_name(chapter_number))
 CharacterFrames.Cast.sheet("elder")
 art.landscape_chapter=chapter_number
 if chapter_number == 1:
  # Paint chapter I scenery textures now instead of mid-run.
  var flora_props := [["tree", Vector2(190, 190)], ["tree", Vector2(210, 210)], ["tree", Vector2(160, 247)], ["teresken", Vector2(30, 30)]]
  for entry in stage.get("decor", []):
   flora_props.append([entry.name, entry.size])
  preload("res://scripts/pixel_flora.gd").prewarm(flora_props)
 art._surface_strip(null,0,WORLD_END,FLOOR_Y,route_depths)
 boss_max_hp = stage.hp
 boar_hp = boss_max_hp
 if not _chapter_unlocked():
  get_tree().call_deferred("change_scene_to_file", "res://scenes/campaign_map.tscn")
  return
 texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 audio = Sound.new()
 audio.chapter=chapter_number
 add_child(audio)
 audio.set_chapter(chapter_number)
 _load_progress()
 _build_ui()
 ui.layer=10
 var overlay:=CanvasLayer.new()
 overlay.layer=5
 add_child(overlay)
 exploration=load("res://scripts/exploration.gd").new()
 exploration.setup(self)
 overlay.add_child(exploration)
 _title()

func _exit_tree()->void:
 CharacterFrames.Cast.sheets.clear()

func _chapter_unlocked() -> bool:
 return true

func _return_title() -> void:
 _open_campaign_map()

## The web demo ("level1_only" export feature) ships chapters I and II.
static func level_one_only() -> bool:
 return OS.has_feature("level1_only")

func _open_campaign_map() -> void:
 paused = false
 _clear_input()
 if ResourceLoader.exists("res://scenes/campaign_map.tscn"):
  get_tree().change_scene_to_file("res://scenes/campaign_map.tscn")
 else:
  _title()

func _load_progress() -> void:
 Chapters.import_first_trial()
 var save := ConfigFile.new()
 if save.load(SAVE_PATH) == OK:
  completed = save.get_value("level%d" % chapter_number, "completed", false)
  best_time = save.get_value("level%d" % chapter_number, "best_time", 0.0)
  muted = save.get_value("settings", "muted", false)
 audio.enabled = not muted

func _save_progress() -> void:
 var save := ConfigFile.new()
 save.load(SAVE_PATH)
 save.set_value("level%d" % chapter_number, "completed", completed)
 save.set_value("level%d" % chapter_number, "best_time", best_time)
 save.set_value("settings", "muted", muted)
 if save.save(SAVE_PATH) != OK:
  _notice("Не удалось сохранить прогресс. Играть можно продолжить.")

func _title() -> void:
 phase = Phase.TITLE
 _clear_input()
 panel.hide()
 chapter_screen.configure(chapter_number, stage, completed, _time(best_time))
 # The journey map already presents the chapter, so the cover screen is
 # skipped and the story starts right away.
 chapter_screen.hide()
 _refresh_ui()
 call_deferred("_advance")

func _label(size: int, color := Color("f4e6bf")) -> Label:
 var label := Label.new()
 # Pixel font sizes snap to the 8-px grid so letters stay crisp.
 size = 16 if size <= 22 else 24 if size <= 32 else 32 if size <= 46 else 48
 label.add_theme_font_override("font", preload("res://scripts/ui/pixel_ui.gd").font())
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
 var UI = preload("res://scripts/ui/pixel_ui.gd")
 var pad := Vector4(14, 8, 14, 10)
 button.add_theme_font_override("font", UI.font())
 button.add_theme_font_size_override("font_size", 16)
 button.add_theme_color_override("font_hover_color", UI.GOLD)
 button.add_theme_stylebox_override("normal", UI.plaque_style(Color(UI.INDIGO, 0.92), UI.GOLD, pad))
 button.add_theme_stylebox_override("pressed", UI.plaque_style(UI.FELT_DARK, UI.GOLD, pad))
 button.add_theme_stylebox_override("hover", UI.plaque_style(UI.FELT, UI.GOLD, pad))
 return button

## Dialogue panel, buttons and the elder's bubble use the same felt plaques
## and pixel font as the title menu and the journey map.
func _pixel_skin() -> void:
 var UI = preload("res://scripts/ui/pixel_ui.gd")
 var font: Font = UI.font()
 panel.add_theme_stylebox_override("panel", UI.plaque_style(Color(UI.INDIGO, 0.96), UI.GOLD, Vector4(28, 22, 28, 20)))
 npc_bubble.add_theme_stylebox_override("panel", UI.plaque_style(Color(UI.INDIGO, 0.94), UI.GOLD, Vector4(20, 16, 20, 16)))
 for label in [heading, npc_text]:
  label.add_theme_font_override("font", font)
  label.add_theme_constant_override("shadow_offset_x", 0)
  label.add_theme_constant_override("shadow_offset_y", 2)
  label.add_theme_color_override("font_shadow_color", UI.INK)
  label.add_theme_constant_override("line_spacing", 6)
 heading.add_theme_color_override("font_color", UI.GOLD)
 npc_text.add_theme_font_size_override("font_size", 16)
 npc_text.add_theme_color_override("font_color", UI.WOOL)
 npc_bubble.size = Vector2(420, 120)
 npc_text.custom_minimum_size = Vector2(380, 84)
 for key in ["normal_font", "bold_font", "italics_font"]:
  body.add_theme_font_override(key, font)
 body.add_theme_constant_override("line_separation", 8)
 body.add_theme_color_override("default_color", UI.WOOL)
 body.add_theme_color_override("font_shadow_color", UI.INK)
 body.add_theme_constant_override("shadow_offset_x", 0)
 body.add_theme_constant_override("shadow_offset_y", 2)
 for button in [primary, secondary]:
  button.add_theme_font_override("font", font)
  button.add_theme_font_size_override("font_size", 16)
  button.add_theme_color_override("font_color", UI.WOOL)
  button.add_theme_color_override("font_hover_color", UI.GOLD)
  button.add_theme_color_override("font_pressed_color", UI.GOLD)
  var pad := Vector4(16, 10, 16, 12)
  button.add_theme_stylebox_override("normal", UI.plaque_style(UI.FELT, UI.WOOL, pad))
  button.add_theme_stylebox_override("hover", UI.plaque_style(UI.FELT.lightened(0.12), UI.GOLD, pad))
  button.add_theme_stylebox_override("pressed", UI.plaque_style(UI.FELT_DARK, UI.GOLD, pad))
 secondary.add_theme_stylebox_override("normal", UI.plaque_style(UI.INDIGO_DARK, UI.MUTED, Vector4(16, 8, 16, 10)))

func _build_ui() -> void:
 ui = CanvasLayer.new()
 add_child(ui)
 var root := Control.new()
 root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 root.mouse_filter = Control.MOUSE_FILTER_IGNORE
 ui.add_child(root)
 player_hud = preload("res://scripts/ui/player_hud.gd").new()
 player_hud.name = "PlayerHUD"
 player_hud.position = Vector2(18, 16)
 player_hud.size = Vector2(370, 64) # ends before the chapter banner at x 400
 player_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
 root.add_child(player_hud)
 player_hud.setup(chapter_number)
 rival_hud=preload("res://scripts/ui/player_hud.gd").new()
 root.add_child(rival_hud)
 rival_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
 rival_hud.offset_left=-433
 rival_hud.offset_right=-18
 rival_hud.offset_top=16
 rival_hud.offset_bottom=80
 rival_hud.setup(chapter_number,true)
 fight_call=_label(62,Color("fff0c0"))
 root.add_child(fight_call)
 fight_call.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 fight_call.offset_left=-310
 fight_call.offset_right=310
 fight_call.offset_top=-120
 fight_call.offset_bottom=-32
 fight_call.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 fight_call.add_theme_constant_override("outline_size",6)
 fight_call.add_theme_color_override("font_outline_color",Color("30252b"))
 chapter_banner = preload("res://scripts/ui/chapter_banner.gd").new()
 chapter_banner.name = "ChapterBanner"
 chapter_banner.position = Vector2(400, 18)
 chapter_banner.size = Vector2(480, 64)
 chapter_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
 root.add_child(chapter_banner)
 hud = _label(22)
 hud.position = Vector2(25, 18)
 root.add_child(hud)
 loot_label = _label(22)
 loot_label.position = Vector2(79, 75)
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
 # Short notices (checkpoints, hints) sit on their own felt plaque under the
 # chapter banner, so the two never overlap.
 banner = _label(16, Color("ffe8a1"))
 banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 banner.add_theme_stylebox_override("normal", preload("res://scripts/ui/pixel_ui.gd").plaque_style(Color("1d2a44"), Color("f2c25b"), Vector4(20, 14, 20, 14)))
 root.add_child(banner)
 pause_button = _button("II")
 pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
 pause_button.position = Vector2(-84, 18)
 pause_button.size = Vector2(60, 55)
 pause_button.pressed.connect(_toggle_pause)
 root.add_child(pause_button)
 sound_button = _button("M")
 sound_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
 sound_button.position = Vector2(-194, 18)
 sound_button.size = Vector2(100, 55)
 sound_button.pressed.connect(_toggle_sound)
 root.add_child(sound_button)
 controls = Control.new()
 controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
 root.add_child(controls)
 controls.add_child(stick)
 stick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
 stick.offset_left=23
 stick.offset_right=178
 stick.offset_top=-177
 stick.offset_bottom=-22
 stick.mouse_filter=Control.MOUSE_FILTER_IGNORE
 _add_action("power", Vector2(-231,-200),true)
 _add_action("jump", Vector2(-240,-100),true)
 _add_action("attack", Vector2(-123,-132),true)
 panel = PanelContainer.new()
 panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 panel.position = Vector2(-380, -265)
 panel.size = Vector2(760, 530)
 panel.add_theme_stylebox_override("panel", _style(Color("102c38f5"), Color("c79c53")))
 root.add_child(panel)
 var column := VBoxContainer.new()
 column.add_theme_constant_override("separation", 14)
 panel.add_child(column)
 heading = _label(38,Color("f3c871"))
 heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 column.add_child(heading)
 body = RichTextLabel.new()
 body.bbcode_enabled = true
 body.fit_content = true
 body.scroll_active = false
 body.mouse_filter = Control.MOUSE_FILTER_IGNORE
 body.add_theme_font_size_override("normal_font_size",23)
 body.add_theme_font_size_override("bold_font_size",25)
 body.add_theme_font_size_override("italics_font_size",23)
 body.add_theme_constant_override("line_separation",5)
 body.add_theme_color_override("default_color",Color("f4e6bf"))
 body.custom_minimum_size = Vector2(700, 275)
 body.size_flags_vertical = Control.SIZE_EXPAND_FILL
 column.add_child(body)
 primary = _button("Начать")
 primary.custom_minimum_size.y = 58
 primary.pressed.connect(_advance)
 column.add_child(primary)
 secondary = _button("Пропустить вступление")
 secondary.custom_minimum_size.y = 48
 secondary.pressed.connect(_secondary)
 column.add_child(secondary)
 npc_bubble = PanelContainer.new()
 npc_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
 npc_bubble.size = Vector2(360, 112)
 npc_bubble.add_theme_stylebox_override("panel", _style(Color("132d35f5"), Color("dfbb76")))
 root.add_child(npc_bubble)
 npc_text = _label(19)
 npc_text.custom_minimum_size = Vector2(310, 75)
 npc_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
 npc_bubble.add_child(npc_text)
 _pixel_skin()
 lesson_arrow = Line2D.new()
 lesson_arrow.width = 6
 lesson_arrow.default_color = Color("ffe394")
 ui.add_child(lesson_arrow)
 lesson_hint=_label(17,Color("ffdf9c"))
 lesson_hint.size=Vector2(220,54)
 lesson_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 lesson_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 ui.add_child(lesson_hint)
 chapter_screen = ChapterPresentation.new()
 chapter_screen.hide()
 root.add_child(chapter_screen)
 root.move_child(sound_button, root.get_child_count() - 1)
 chapter_screen.start_requested.connect(_advance)

func _add_action(action: String, offset: Vector2, right_side: bool) -> void:
 var button: Button = AttackButton.new()
 button.action = action
 if action=="power":
  button.super_symbol = true
 button.focus_mode = Control.FOCUS_NONE
 button.expand_icon = true
 button.add_theme_constant_override("icon_max_width", 88)
 for state in ["normal", "hover", "pressed", "focus"]:
  button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
 button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT if right_side else Control.PRESET_BOTTOM_LEFT)
 button.position = offset
 button.size = Vector2(100, 100)
 button.button_down.connect(func():
  touch_actions[action] = true
  _queue_attack(action))
 button.button_up.connect(func(): touch_actions[action] = false)
 controls.add_child(button)
 action_buttons[action] = button

## Chapter I story lines follow the language setting.
func _intro_lines() -> Array:
 return INTRO if Kazakh.enabled else INTRO_RU

func _outro_lines() -> Array:
 if chapter_number != 1:
  return stage.outro
 return OUTRO if Kazakh.enabled else OUTRO_RU

## Chapter I text in Kazakh; other chapters keep the source line.
func _kk(text: String) -> String:
 return Kazakh.t(text) if chapter_number <= 2 else text

func _show_panel(title: String, text: String, action: String) -> void:
 title = _kk(title)
 text = _kk(text)
 action = _kk(action)
 var story := phase in [Phase.INTRO,Phase.OUTRO] or (chapter_number in [3,5] and phase==Phase.ENCOUNTER)
 body.custom_minimum_size = Vector2(950,70) if story else Vector2(700,275)
 panel.offset_left = -550 if story else -380
 panel.offset_right = 550 if story else 380
 panel.offset_top = 34 if story else -265
 panel.offset_bottom = 342 if story else 265
 panel.grow_vertical = Control.GROW_DIRECTION_BOTH
 primary.custom_minimum_size.y = 48
 body.add_theme_font_size_override("normal_font_size",16)
 body.add_theme_font_size_override("bold_font_size",16)
 if story and chapter_number<=2:
  # Subtitle strip pinned above the bottom edge: it grows upward, so a
  # longer line never pushes the button off screen.
  body.custom_minimum_size = Vector2(950,24)
  body.add_theme_font_size_override("normal_font_size",16)
  body.add_theme_font_size_override("bold_font_size",16)
  primary.custom_minimum_size.y = 38
  panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
  panel.offset_bottom = 346
  panel.offset_top = 346 - 150
 var compact := lesson_open and not story
 if compact:
  # Control hints: a small card near the top that leaves the field visible.
  body.custom_minimum_size = Vector2(600,40)
  body.add_theme_font_size_override("normal_font_size",16)
  body.add_theme_font_size_override("bold_font_size",16)
  primary.custom_minimum_size.y = 38
  panel.grow_vertical = Control.GROW_DIRECTION_END
  panel.offset_left = -340
  panel.offset_right = 340
  panel.offset_top = -262
  panel.offset_bottom = -262 + 150
 heading.add_theme_font_size_override("font_size",16 if compact or story else 24)
 _clear_input()
 if is_instance_valid(chapter_screen):
  chapter_screen.hide()
 heading.text = title
 body.text = _story_markup(text)
 primary.text = action
 panel.show()
 secondary.visible = phase in [Phase.WON, Phase.LOST] or paused
 secondary.text = _kk("Карта пути" if phase in [Phase.WON,Phase.LOST] or paused else "Пропустить вступление")

func _advance() -> void:
 if paused:
  _toggle_pause()
  return
 if lesson_open:
  lesson_open = false
  lesson_arrow.hide()
  panel.hide()
  _clear_input()
  _refresh_ui()
  return
 if phase == Phase.TITLE:
  _restart(false)
  phase = Phase.INTRO
  dialog_index = 0
  _show_dialog(_intro_lines())
 elif phase == Phase.INTRO:
  dialog_index += 1
  if dialog_index < _intro_lines().size():
   _show_dialog(_intro_lines())
  else:
   phase = Phase.EXPLORE
   panel.hide()
   banner_timer = 0
   fade_in = 0.7
 elif phase == Phase.ENCOUNTER:
  phase = Phase.FIGHT
  boar_state = "approach"
  panel.hide()
 elif phase == Phase.OUTRO:
  dialog_index += 1
  if dialog_index < _outro_lines().size():
   _show_dialog(_outro_lines())
  else:
   phase = Phase.WON
   _show_results()
 elif phase == Phase.WON:
  _open_campaign_map()
 elif phase == Phase.LOST:
  _retry()
 _refresh_ui()

func _secondary() -> void:
 if phase == Phase.INTRO:
  phase = Phase.EXPLORE
  panel.hide()
  fade_in = 0.7
  _clear_input()
 elif phase == Phase.WON:
  _return_title()
 else:
  _return_title()
  return
 _refresh_ui()

func _retry() -> void:
 if checkpoint:
  _restart(true)
 else:
  var kept_loot := collected.duplicate()
  var kept_deaths := deaths
  var kept_elapsed := elapsed
  _restart(false)
  collected = kept_loot
  deaths = kept_deaths
  elapsed = kept_elapsed

var story_director = preload("res://scripts/story_scene.gd").new()
var story_line_at := 0.0
## Fades the first gameplay frames in after the intro cutscene.
var fade_in := 0.0

func _show_dialog(lines: Array) -> void:
 story_line_at = clock
 _show_panel(lines[dialog_index][0], lines[dialog_index][1], "Продолжить" if phase == Phase.INTRO else "Далее")

func _restart(at_encounter: bool) -> void:
 audio.start_score()
 _reset_stride()
 countdown=0.0
 lens=1.0
 scale=Vector2.ONE
 position=Vector2.ZERO
 death_at=-1.0
 victory_timer=-1.0
 horse_event=-1.0
 horse_fled=false
 herd_contact_at=-1.0
 charge_speed=0.0
 position.y=0
 camera_y=0
 chapter_screen.hide()
 hero = Vector2(checkpoint_x, checkpoint_y) if at_encounter else stage.get("hero_spawn", Vector2(180, FLOOR_Y))
 boar = stage.get("boss_spawn", Vector2(4680, FLOOR_Y))
 hp = MAX_HP
 grounded = true
 landing_timer = 0
 swing_hits.clear()
 attack_buffer = 0
 heal_timer = 0
 footstep_timer = 0
 boss_chain = 0
 boss_combo_left = 0
 boss_attack_start = boar.x
 boss_attack_target = boar.x
 boar_facing = -1
 charge_direction = -1
 boar_hp = boss_max_hp
 boar_state = "approach"
 boar_timer = 0
 vertical_speed = 0
 facing = 1
 attack_timer = 0
 air_kick=false
 elder_started_at=0.0
 elder_intro=1.35 if not at_encounter else 0.0
 drink_time=0.0
 super_delay=0.0
 super_charge_hits=0
 super_timer = 0
 empowered = false
 super_used = false
 dodge_timer = 0
 dodge_cooldown = 0
 invulnerable = 0
 shake = 0
 hit_flash = 0
 if not at_encounter:
  defeated_enemies.clear()
  found_tracks.clear()
  npc_passed = false
  training_stage = 0
  run_distance = 0
  lesson_open = false
  route_platforms = stage.platforms.duplicate()
  attack_count = 0
  collected.clear()
  collected_supplies.clear()
  herbs = [false, false]
  dummy_hp = 3
  checkpoint = false
  checkpoint_x=180
  checkpoint_y=FLOOR_Y
  elapsed = 0
  deaths = 0
  damage_taken = 0
  tutorial = {"move": false, "jump": false, "attack": false, "run": false}
 particles.clear()
 if is_instance_valid(exploration) and not at_encounter:
  exploration.reset()
 phase = Phase.FIGHT if at_encounter and checkpoint_x>=ARENA_START else Phase.EXPLORE
 if at_encounter:
  horse_fled=checkpoint_x>=ARENA_START
  horse_event=6.0 if horse_fled else -1.0
 paused = false
 _clear_input()
 panel.hide()
 camera_x = clampf(hero.x - 430, 0, WORLD_END - 1280)
 _refresh_ui()

func _clear_input() -> void:
 stick.release()
 touch_actions.clear()
 screen_touches.clear()
 keys.clear()
 previous.clear()
 attack_buffer = 0.0

func _toggle_pause() -> void:
 if lesson_open: return
 if phase not in [Phase.EXPLORE, Phase.FIGHT]:
  return
 paused = not paused
 _clear_input()
 if paused:
  _show_panel("Пауза", "Вернуться к игре или выйти на карту испытаний?", "Продолжить")
  secondary.text=_kk("Выход")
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
 if not controls.visible:
  if event is InputEventScreenTouch and not event.pressed:
   stick.track(event.index,event.position,false,false)
   screen_touches.erase(event.index)
  elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
   stick.track(-2,event.position,false,false)
 if controls.visible:
  if event is InputEventScreenTouch or event is InputEventScreenDrag:
   var start:bool=event is InputEventScreenTouch and event.pressed
   var down:bool=not (event is InputEventScreenTouch and not event.pressed)
   if stick.track(event.index,event.position,down,start):
    get_viewport().set_input_as_handled()
    return
   if start:
    for action in action_buttons:
     var button:Button=action_buttons[action]
     if button.visible and button.get_global_rect().has_point(event.position):
      screen_touches[event.index]=action
      _queue_attack(action)
      break
   if screen_touches.has(event.index):
    if not down: screen_touches.erase(event.index)
    get_viewport().set_input_as_handled()
    return
  elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
   if stick.track(-2,event.position,event.pressed,event.pressed):
    get_viewport().set_input_as_handled()
    return
  elif event is InputEventMouseMotion and stick.owner_id==-2:
   stick.track(-2,event.position,true,false)
   return
 if event is InputEventKey:
  var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
  if event.echo:
   return
  if event.pressed:
   if code == KEY_ESCAPE:
    _toggle_pause()
   elif code == KEY_M:
    _toggle_sound()
   elif code == KEY_ENTER and (panel.visible or phase == Phase.TITLE):
    _advance()
  if code in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT, KEY_SPACE, KEY_J, KEY_G, KEY_K, KEY_L]:
   keys[code] = event.pressed
   if event.pressed and code in [KEY_J,KEY_G]:
    _queue_attack("attack")

func _queue_attack(action: String) -> void:
 if action=="attack" and (exploration.room_grounded if exploration.inside else grounded) and _control_unlocked(action) and not paused and not lesson_open and phase in [Phase.EXPLORE,Phase.FIGHT]:
  attack_buffer = 0.34

func _held(action: String) -> bool:
 if not _control_unlocked(action):
  return false
 if action=="left" and stick.displacement.x < -0.18: return true
 if action=="right" and stick.displacement.x > 0.18: return true
 if action=="run" and absf(stick.displacement.x) > 0.66: return true
 if screen_touches.values().has(action) or touch_actions.get(action, false):
  return true
 var bindings := {"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "jump": [KEY_SPACE], "attack": [KEY_J, KEY_G], "run": [KEY_K], "power": [KEY_L]}
 for key in bindings[action]:
  if keys.get(key, false):
   return true
 return false

func _reset_stride() -> void:
 stride_moving = false
 run_clock = 0.0

func _wants_to_sprint(movement: float) -> bool:
 return movement != 0.0 and _held("run") and not air_kick

func _step_stride(_delta: float, distance: float, _sprinting: bool, on_ground: bool) -> void:
 stride_moving = on_ground and distance > 0.1
 if not on_ground:
  return
 if stride_moving:
  var mounted: bool = _is_mounted() and not exploration.inside
  run_clock = fposmod(run_clock + distance / (140.0 if mounted else 114.0), 1.0)

func _stride_frame() -> int:
 return floori(run_clock * 6.0)

func _air_frame(speed: float, takeoff: float) -> int:
 return clampi(floori((speed + takeoff) * 3.0 / takeoff), 0, 5)

var base_position := Vector2.ZERO
const BOSS_CAM_MARGIN := 230.0
const BOSS_CAM_MIN_ZOOM := 0.62
const BOSS_CAM_MAX_ZOOM := 1.25

## Boss fight framing: keep hero and boar both in view with a margin, zoom
## out when they drift apart, look ahead along a charge, and never show
## beyond the clearing. Returns {} when another camera rule applies.
func _boss_camera() -> Dictionary:
 if not (chapter_number==1 and phase==Phase.FIGHT and boar_hp>0):
  return {}
 var lead:=0.0
 var speed:=4.0
 match boar_state:
  "windup":
   lead=charge_direction*140.0
   speed=5.0
  "charge":
   lead=charge_direction*300.0
   speed=7.5
 var boar_focus:=clampf(boar.x+lead,ARENA_START,WORLD_END)
 var a:=minf(hero.x,boar_focus)
 var b:=maxf(hero.x,boar_focus)
 # The margin shrinks as the fighters drift apart, so even wall-to-wall fits.
 var margin:=lerpf(BOSS_CAM_MARGIN,130.0,smoothstep(700.0,1700.0,b-a))
 var zoom:=clampf(1280.0/(b-a+margin*2.0),BOSS_CAM_MIN_ZOOM,BOSS_CAM_MAX_ZOOM)
 var half:=640.0/zoom
 var center:=clampf((a+b)*0.5,ARENA_START-300.0+half,WORLD_END-half)
 return {"x":center-640.0,"zoom":zoom,"speed":speed}

## Extra world width visible on each side when the camera zooms out.
func _view_margin() -> float:
 return 640.0*(1.0/lens-1.0) if lens<1.0 else 0.0
## Screen shake moves the whole world layer, so actors shake with the ground.
func _shake_offset() -> Vector2:
 if shake<=0.05 or not preload("res://scripts/settings.gd").shake:
  return Vector2.ZERO
 var t:=Time.get_ticks_msec()*0.001
 return Vector2(sin(t*70.0),cos(t*53.0))*shake

## Young Erasyl jumps high (about 170 px) so he can vault the boss boar.
const YOUTH_JUMP := 760.0
## Feet must rise above this height to pass over the boss instead of bumping it.
const BOSS_CLEARANCE := 95.0
const HERO_HALF_WIDTH := 18.0
func _foot_jump() -> float:
 return YOUTH_JUMP if chapter_number==1 else FOOT_JUMP

## Solid bodies the hero cannot walk through: {"l","r","top"} in world units.
## A hero whose feet are above "top" passes over them.
func _body_blockers() -> Array:
 var result:=[]
 if chapter_number==1 and phase==Phase.FIGHT and boar_hp>0:
  result.append({"l":boar.x-80.0,"r":boar.x+80.0,"top":FLOOR_Y-BOSS_CLEARANCE})
 return result

## Keep the hero on his side of every body unless he is above it.
func _block_by_bodies(old_x:float, next_x:float, feet_y:float) -> float:
 for body in _body_blockers():
  if feet_y<=float(body.top):
   continue
  var center:=(float(body.l)+float(body.r))*0.5
  if old_x<center and next_x>old_x:
   next_x=minf(next_x,maxf(old_x,float(body.l)-HERO_HALF_WIDTH))
  elif old_x>=center and next_x<old_x:
   next_x=maxf(next_x,minf(old_x,float(body.r)+HERO_HALF_WIDTH))
 return next_x

## Terrain drag (a ford slows the horse); 1.0 is open ground.
func _ground_speed_factor(_x: float) -> float:
 return 1.0

## Enemies on the main route, for the HUD counter (subclasses count them).
func _enemy_total() -> int:
 return 0

func _combo_enabled() -> bool:
 return chapter_number==1 and not _is_mounted()

func _physics_process(delta: float) -> void:
 # Hitstop: freeze the whole scene on impact so every hit lands with weight.
 if hitstop>0.0 and not paused:
  hitstop=maxf(0.0,hitstop-delta)
  shake=move_toward(shake,0,delta*20)
  position=base_position+_shake_offset()
  _refresh_ui()
  queue_redraw()
  return
 var previous_boar:=boar.x
 if not paused:
  clock += delta
  if phase==Phase.CINEMATIC:
   _tick_cinematic(delta)
  banner_timer = maxf(0, banner_timer - delta)
  if phase in [Phase.EXPLORE, Phase.FIGHT]:
   _tick(delta)
  boar_stride=fposmod(boar_stride+absf(boar.x-previous_boar)*6/137.0,6.0)
  _tick_particles(delta)
  shake = move_toward(shake, 0, delta * 35)
  hit_flash = maxf(0, hit_flash - delta)
 var approach := chapter_number==1 and phase==Phase.CINEMATIC and victory_timer<0
 var focus_x:float=hero.x
 var target := clampf(focus_x - 430, 0, WORLD_END - 1280)
 if approach:
  var herd_focus:float=(boar.x+_herd_start())*0.5
  var handoff:=smoothstep(0.3,2.0,horse_event-herd_contact_at) if horse_fled else 0.0
  target=clampf(lerpf(herd_focus,(hero.x+boar.x)*0.5,handoff)-get_viewport_rect().size.x*0.5,0,WORLD_END-1280)
 var closing_shot:=chapter_number==1 and phase==Phase.CINEMATIC and victory_timer>=0
 if _boss_present() or closing_shot: target=clampf((hero.x+boar.x)*0.5-get_viewport_rect().size.x*0.5,0,WORLD_END-1280)
 elif arena_lock.y>arena_lock.x:
  target=clampf((arena_lock.x+arena_lock.y)*0.5-get_viewport_rect().size.x*0.5,0,WORLD_END-1280)
 var follow:=5.0
 var boss_cam:=_boss_camera()
 if not boss_cam.is_empty():
  target=boss_cam.x
  follow=boss_cam.speed
 camera_x = lerpf(camera_x, target, 1.0-exp(-delta*follow))
 camera_y = move_toward(camera_y,maxf(0,hero.y-FLOOR_Y) if phase in [Phase.EXPLORE,Phase.FIGHT] else 0,delta*300)
 var arena := _boss_present()
 var desired_zoom := clampf(1000.0 / maxf(1.0,absf(hero.x-boar.x)+180.0),1.0,1.4) if arena else 1.0
 if not boss_cam.is_empty():
  desired_zoom=boss_cam.zoom
 if closing_shot:desired_zoom=lerpf(1.48,1.22,smoothstep(1.3,2.1,victory_timer))
 lens=lerpf(lens,desired_zoom,1.0-exp(-delta*4.5))
 scale=Vector2.ONE*lens
 var pivot:=get_viewport_rect().size.x*0.5
 base_position=Vector2(pivot*(1.0-lens),(FLOOR_Y-120)*(1.0-lens)-camera_y*lens)
 position=base_position+_shake_offset()
 if lesson_open:
  lesson_arrow.position.y=sin(clock*6)*5
 _refresh_ui()
 if qa_enabled:
  var state := {"phase": Phase.keys()[phase], "x": hero.x, "y": hero.y, "hp": hp, "boar_x": boar.x, "boar_hp": boar_hp, "boar_state": boar_state, "boar_timer": boar_timer, "facing": facing, "collected": collected.size(), "paused": paused, "elapsed": elapsed, "completed": completed, "best_time": best_time}
  JavaScriptBridge.eval("window.__qabanbayState=" + JSON.stringify(state), true)
 queue_redraw()

func _boss_present() -> bool:
 return chapter_number==1 and phase==Phase.FIGHT and boar_hp>0

func _begin_faceoff() -> void:
 countdown=3.2
 _clear_input()
 audio.play("tutorial")

func _counting_in(dt: float) -> bool:
 if countdown<=0.0: return false
 var beat:=ceili(countdown/0.8)
 countdown=maxf(0.0,countdown-dt)
 if ceili(countdown/0.8)<beat and countdown>0.0: audio.play("charge" if countdown<=0.81 else "tutorial")
 return true

func _tick(delta: float) -> void:
 if phase not in [Phase.EXPLORE, Phase.FIGHT] or paused:
  return
 if _advance_drink(delta): return
 super_delay=maxf(0,super_delay-delta)
 if elder_intro>0.0:
  elder_intro=maxf(0.0,elder_intro-delta)
  elapsed+=delta
  return
 if is_instance_valid(exploration) and exploration.step(delta):
  return
 _tutorial_step()
 if lesson_open: return
 elapsed += delta
 if hp < MAX_HP:
  heal_timer += delta
  if heal_timer >= 5.0:
   hp = mini(MAX_HP, hp + 1)
   heal_timer = 0
   audio.play("heal")
   _burst(hero - Vector2(0, 55), Color("a4df88"), 7)
 else:
  heal_timer = 0
 footstep_timer = maxf(0, footstep_timer - delta)
 grounded = _supported(hero)
 landing_timer = maxf(0, landing_timer - delta)
 attack_buffer = maxf(0, attack_buffer - delta)
 if _held("attack") and not previous.get("attack", false):
  attack_buffer = maxf(attack_buffer,0.34)
 var swinging := attack_timer>0.0
 attack_timer = maxf(0, attack_timer - delta)
 if _combo_enabled():
  combo_window = maxf(0.0, combo_window - delta)
  attack_cooldown = maxf(0.0, attack_cooldown - delta)
  if swinging and attack_timer<=0.0:
   # The finisher ends the string; jabs leave a short window to continue.
   if combo_step>=COMBO.size():
    combo_step=0
    attack_cooldown=0.12
   else:
    combo_window=COMBO_WINDOW
  elif attack_timer<=0.0 and combo_window<=0.0:
   combo_step=0
  hurt_push=move_toward(hurt_push,0.0,delta*1500.0)
 super_timer = maxf(0, super_timer - delta)
 dodge_timer = maxf(0, dodge_timer - delta)
 dodge_cooldown = maxf(0, dodge_cooldown - delta)
 invulnerable = maxf(0, invulnerable - delta)
 var movement := float(_held("right")) - float(_held("left"))
 if movement != 0 and dodge_timer <= 0 and not (_combo_enabled() and attack_timer>0.0):
  facing = signf(movement)
  tutorial.move = true
 if _held("jump") and not previous.get("jump", false) and grounded and attack_timer<=0.0:
  vertical_speed = -HORSE_JUMP if _is_mounted() else -_foot_jump()
  tutorial.jump = true
  audio.play("jump")
 var sprinting := _wants_to_sprint(movement)
 if sprinting:
  tutorial.run = true
 if int(elapsed/13.0)>int((elapsed-delta)/13.0):
  audio.play("bird")
 var old_x := hero.x
 if elder_started_at<0 and hero.x>335:elder_started_at=elapsed
 var speed := RUN_SPEED if sprinting else SPEED
 if _is_mounted():
  speed = 315.0 if sprinting else 235.0
 if hero.y > FLOOR_Y + 8 and _in_shallows(hero.x):
  speed *= 0.55
 speed *= _ground_speed_factor(hero.x)
 var horizontal_speed := movement * speed
 if _combo_enabled():
  if attack_timer>0.0 and combo_step>0:
   # Swings root the hero and carry a short forward lunge into the target.
   horizontal_speed=facing*_lunge_speed()
  horizontal_speed+=hurt_push
 _move_hero(delta, horizontal_speed)
 if not grounded:
  attack_timer=0.0
  attack_buffer=0.0
  super_timer=0.0
 _step_stride(delta, absf(hero.x - old_x), sprinting, grounded)
 if grounded and _floor_exists(hero.x):
  bank_point=hero
 if is_instance_valid(exploration):
  exploration.after_motion(old_x)
  if exploration.inside or exploration.bounce>0 or exploration.collapsing:return
 if phase == Phase.LOST:
  return
 if grounded and absf(hero.x - old_x) > 0.1 and dodge_timer <= 0 and footstep_timer <= 0:
  audio.play("hoof" if _is_mounted() else "step")
  if _is_mounted() and sprinting:_hoof_dust(hero,facing)
  footstep_timer = (0.36 if sprinting else 0.47) if _is_mounted() else (0.22 if sprinting else 0.30)
  if sprinting and not _is_mounted():
   _burst(hero - Vector2(facing * 13, 3), Color("#c8ad7c"), 2)
 if attack_timer <= 0 and attack_cooldown<=0.0:
  if _held("power") and super_charge_hits>=SUPER_REQUIRED_HITS and grounded:
   _attack(true)
  elif _combo_enabled():
   # Every press queues one swing; holding the button does not auto-chain.
   if attack_buffer>0.0 and grounded:
    _attack()
    attack_buffer=0
  elif (_held("attack") or attack_buffer > 0) and (grounded or _is_mounted() or attack_buffer>0):
   _attack()
   attack_buffer = 0
 _resolve_attack()
 if grounded and air_kick:
  _burst(hero-Vector2(0,3),Color("c8ad7c"),6)
  attack_timer=0
  air_kick=false
 if lesson_open and _held(lesson_target):
  lesson_open=false
  lesson_arrow.hide()
 if chapter_number==1 and training_stage<6:
  if training_stage==2:
   hero.x=minf(hero.x,1200.0)
  if training_stage==3 and dummy_hp>0:
   hero.x = minf(hero.x,1345)
  _tutorial_step()
 if hero.x > _elder_x() + 75:
  npc_passed = true
 for action in ["jump", "run", "attack"]:
  previous[action] = _held(action)
 _pickups()
 for point in stage.get("checkpoints",[]):
  if hero.x>=point and hero.x<point+130 and grounded and point>checkpoint_x:
   checkpoint=true
   checkpoint_x=point
   checkpoint_y=hero.y
   _notice("Каменный ориентир · путь сохранён")
   audio.play("pickup")
 var ambush_open:=arena_lock.y>arena_lock.x
 if chapter_number==1 and not ambush_open and grounded and _floor_exists(hero.x) and hero.x>ARENA_START-650 and checkpoint_x<ARENA_START:
  checkpoint = true
  checkpoint_x=ARENA_START+80
  _notice("Впереди табун")
  audio.play("pickup")
 if chapter_number==1 and not ambush_open and phase==Phase.EXPLORE and hero.x>=ARENA_START-420 and horse_event<0:
  horse_event=0.0
  phase=Phase.CINEMATIC
  _clear_input()
  _notice("Кабан атакует табун!")
 if chapter_number == 1 and phase == Phase.FIGHT:
  _tick_boar(delta)

func _pickups() -> void:
 if chapter_number==1 and training_stage>=6:
  for i in range(herd_tracks.size()):
   if not found_tracks.has(i) and absf(hero.x-herd_tracks[i])<86 and grounded:
    found_tracks[i]=true
    _notice((Kazakh.HERD_CLUES if chapter_number==1 and Kazakh.enabled else HERD_CLUES)[mini(i,HERD_CLUES.size()-1)])
    audio.play("tutorial")
 for i in range(route_charms.size()):
  if not collected.has(i) and hero.distance_to(route_charms[i]) < 35:
   collected[i] = true
   _burst(route_charms[i], Color("f1d6a6"), 7)
   if collected.size() == 1:
    _notice("Асык · найденная игральная косточка")
   audio.play("pickup")
 for index in range(route_supplies.size()):
  if collected_supplies.has(index):
   continue
  var at: Vector2 = route_supplies[index]
  if not grounded or absf(hero.x - at.x) > 30.0 or absf(hero.y - at.y) > 24.0:
   continue
  collected_supplies[index] = true
  _start_drink(1)
  _burst(at - Vector2(0, 28), Color("#8ed3bd"), 9)
  break

func _start_drink(restore:int) -> void:
 drink_time=0.85
 drink_heal=restore
 stride_moving=false
 attack_timer=0
 if not exploration.inside or exploration.room.kind!="passage":_clear_input()

func _advance_drink(dt:float) -> bool:
 if drink_time<=0: return false
 drink_time=maxf(0,drink_time-dt)
 if drink_time<=0:
  hp=mini(MAX_HP,hp+drink_heal)
  heal_timer=0
  audio.play("heal")
 if exploration.inside: exploration.queue_redraw()
 return true

func _is_mounted() -> bool:
 return chapter_number in [2,3]

func _attack(power: bool = false) -> void:
 var on_floor:bool=exploration.room_grounded if exploration.inside else grounded and vertical_speed>=0.0
 if not on_floor or drink_time>0.0 or attack_timer>0.0 or (power and super_charge_hits<SUPER_REQUIRED_HITS): return
 empowered=power
 air_kick=false
 attack_timer = 0.30
 attack_length = 0.30
 if _combo_enabled():
  if power:
   combo_step=0
  else:
   combo_step=combo_step+1 if combo_window>0.0 and combo_step<COMBO.size() else 1
   combo_window=0.0
   attack_length=float(COMBO[combo_step-1].time)
   attack_timer=attack_length
 if power:
  super_used = true
  super_charge_hits=0
  super_delay=0.0
  super_timer = SUPER_EFFECT_TIME
  audio.play("charge")
  shake = 5
 attack_count += 1
 swing_hits.clear()
 tutorial.attack = true
 attack_landed = false
 audio.play("spear")

func _strike_damage() -> int:
 if empowered: return SUPER_DAMAGE
 if _combo_enabled() and combo_step>0: return int(COMBO[combo_step-1].damage)
 return 1

func _swing() -> Dictionary:
 return COMBO[clampi(combo_step-1,0,COMBO.size()-1)]

func _swing_progress() -> float:
 return 1.0-attack_timer/maxf(0.001,attack_length)

## Forward step during a swing: strongest just before the hit window opens.
func _lunge_speed() -> float:
 var swing:=_swing()
 var t:=_swing_progress()
 var opens:float=swing.active.x
 return float(swing.lunge)*smoothstep(0.0,opens,t)*(1.0-smoothstep(opens,opens+0.25,t))*2.2

## Impact feedback shared by every chapter I target.
func _impact(at:Vector2, hits:int=1) -> void:
 var swing:=_swing()
 var strong:=empowered or combo_step>=COMBO.size()
 hitstop=maxf(hitstop,0.16 if empowered else float(swing.stop)+0.012*maxi(0,hits-1))
 shake=maxf(shake,9.0 if empowered else float(swing.shake))
 _burst(at,Color("ffe6a8") if strong else Color("ffdb8f"),12 if strong else 8)
 for i in range(5 if strong else 3):
  particles.append({"p":at,"v":Vector2(facing*(260+i*90),-120+i*55),"life":0.18,"color":Color("fff6dd")})
 audio.play("break" if strong else "hit")

func _register_normal_hit() -> void:
 if not empowered:
  super_charge_hits=mini(SUPER_REQUIRED_HITS,super_charge_hits+1)

func _weapon_rect() -> Rect2:
 if air_kick:return Rect2(hero.x-38,minf(dive_previous_y,hero.y)-5,76,absf(hero.y-dive_previous_y)+65)
 var reach := 190.0 if _is_mounted() else 150.0
 var height := 170.0 if _is_mounted() else 101.0
 return Rect2(hero.x + (0.0 if facing > 0 else -reach), hero.y-height, reach, height)

func _can_hit(target: Rect2, key: String) -> bool:
 var active:=attack_timer<=0.15 and attack_timer>=0.055 if empowered else attack_timer<=0.24 and attack_timer>=0.06
 if _combo_enabled() and not empowered and combo_step>0:
  var t:=_swing_progress()
  active=t>=float(_swing().active.x) and t<=float(_swing().active.y)
 return active and grounded and not swing_hits.has(key) and _weapon_rect().intersects(target)

func _resolve_attack() -> void:
 if attack_timer <= 0 or phase not in [Phase.EXPLORE, Phase.FIGHT]:
  return
 var finisher:=_combo_enabled() and combo_step>=COMBO.size()
 if dummy_hp > 0 and _can_hit(Rect2(1385, FLOOR_Y - 100, 50, 100), "dummy"):
  swing_hits.dummy = true
  attack_landed = true
  _register_normal_hit()
  # The straw dummy only gives way to a complete combo.
  dummy_hp = 0 if finisher or not _combo_enabled() and dummy_hp<=1 else maxi(1, dummy_hp - 1)
  _impact(Vector2(1410, FLOOR_Y - 70))
  if dummy_hp == 0:
   _notice("Серия удалась! Продолжай путь.")
   audio.play("break")
 if phase == Phase.FIGHT and boar_hp > 0 and _can_hit(_boss_rect(), "boss"):
  swing_hits.boss = true
  var damage:=_strike_damage()
  if empowered: damage=mini(damage,maxi(0,boar_hp-1))
  boar_hp = maxi(0, boar_hp - damage)
  attack_landed = true
  if not empowered:
   _register_normal_hit()
  hit_flash = 0.16
  if boar_state == "stunned":
   # A dazed boar rocks back from every spear hit.
   boar.x=clampf(boar.x+facing*(60.0 if finisher else 14.0),ARENA_START+70,WORLD_END-170)
  elif boar_state == "recover":
   boar_state = "stagger"
   boar_timer = 0.28
  if boar_hp <= 0:
   _win()
  else:
   _impact(boar - Vector2(boar_facing*-20, 70))

func _boss_rect() -> Rect2:
 return Rect2(boar.x - 80, FLOOR_Y - 120, 160, 120)

## Last solid footing, used to put the hero back on the bank after a dunk.
var bank_point := Vector2(180, 550)

func _stream_at(x:float) -> Vector2:
 for span in stage.get("streams",[]):
  if x>span.x and x<span.y:
   return span
 return Vector2.ZERO

func _fall_in_water(creek:Vector2) -> void:
 audio.play("water")
 for i in range(14):
  particles.append({"p":Vector2(hero.x+(i-7)*6,FLOOR_Y+28),"v":Vector2((i-7)*28,-260-(i%4)*70),"life":0.6,"color":Color("cfeef2") if i%2 else Color("6fb6c8")})
 shake=maxf(shake,5.0)
 hp-=1
 damage_taken+=1
 heal_timer=0
 vertical_speed=0
 hurt_push=0.0
 attack_timer=0.0
 combo_step=0
 # Back to the bank he jumped from.
 var side:=-1.0 if bank_point.x<=creek.x else 1.0
 hero=Vector2(creek.x-60.0 if side<0 else creek.y+60.0,FLOOR_Y)
 hero.y=_floor_at(hero.x)
 grounded=true
 invulnerable=1.2
 if hp<=0:
  deaths+=1
  phase=Phase.LOST
  _show_panel("Ручей","Разбегись (K) и прыгай у самого берега — так ручей легко перемахнуть.","К привалу")
 else:
  _notice("Разбегись и прыгай у самого берега")

func _draw_streams() -> void:
 var width:=get_viewport_rect().size.x
 var margin:=_view_margin()
 for span in stage.get("streams",[]):
  var a:float=span.x-camera_x
  var b:float=span.y-camera_x
  if b< -margin-40 or a>width+margin+40:
   continue
  var w:=b-a
  # Earthen banks, then the creek water with drifting light glints.
  draw_rect(Rect2(a-2,FLOOR_Y+2,w+4,720),Color("3d2c1f"))
  draw_rect(Rect2(a+4,FLOOR_Y+12,w-8,720),Color("2b4f58"))
  var surface:=FLOOR_Y+26.0
  draw_rect(Rect2(a+4,surface,w-8,720),Color("2f7f95"))
  draw_rect(Rect2(a+4,surface+10,w-8,720),Color("246a80"))
  draw_rect(Rect2(a+4,surface+34,w-8,720),Color("1c566a"))
  for i in range(int(w/14.0)):
   var gx:=a+8+fposmod(i*14.0+clock*22.0*(1.0 if i%2 else -0.6),w-20)
   draw_rect(Rect2(roundf(gx),surface+2+(i%3)*5,6+(i%2)*4,2),Color(0.85,0.96,1.0,0.75 if i%3==0 else 0.4))
  draw_rect(Rect2(a+4,surface,w-8,2),Color("bfe7ee"))
  for side in [a, b-10]:
   draw_rect(Rect2(side,FLOOR_Y+2,10,surface-FLOOR_Y+6),Color("5b4532"))
   draw_rect(Rect2(side+2,surface-4,6,5),Color("8a8a7a"))

func _solids() -> Array:
 return route_platforms

func _floor_at(x:float) -> float:
 return preload("res://scripts/landform.gd").surface(x,route_depths,FLOOR_Y)

func _floor_exists(x:float) -> bool:
 return _floor_at(x)<10000

func _in_shallows(x: float) -> bool:
 for basin in route_depths:
  if basin.get("water",false) and basin.depth>0 and x>basin.span.x and x<basin.span.y:
   return true
 return false

func _supported(at: Vector2) -> bool:
 if absf(at.y - _floor_at(at.x)) < 0.5:
  return true
 for solid in route_platforms:
  if absf(at.y - solid.position.y) < 0.5 and at.x + 17 > solid.position.x and at.x - 17 < solid.end.x:
   return true
 return false

func _move_hero(delta:float,horizontal_speed:float)->void:
 dive_previous_y=hero.y
 var distance:=maxf(absf(horizontal_speed),absf(vertical_speed)+GRAVITY*delta)*delta
 var steps:=clampi(ceili(distance/8.0),1,64)
 for i in range(steps):
  _move_hero_step(delta/steps,horizontal_speed*(0.35 if air_kick else 1.0))
  if phase==Phase.LOST:break

func _move_hero_step(delta: float, horizontal_speed: float) -> void:
 var old := hero
 var next_x := clampf(hero.x + horizontal_speed * delta, ARENA_START + 40 if phase == Phase.FIGHT else 50, WORLD_END - 80)
 if arena_lock.y>arena_lock.x:
  next_x=clampf(next_x,arena_lock.x+30.0,arena_lock.y-30.0)
 next_x=_block_by_bodies(old.x,next_x,hero.y)
 var old_floor:=_floor_at(old.x)
 if old_floor<10000 and old.y>old_floor+0.1:
  old.y=old_floor
  hero.y=old_floor
  vertical_speed=0
  grounded=true
 # The terrain is solid below its surface, including the inside of both banks.
 var side:=signf(horizontal_speed)
 if side!=0 and not (grounded and vertical_speed>=0):
  var allowance:=0.2
  if _floor_at(next_x+side*16)<old.y-allowance:
   var safe_x:=old.x
   var blocked_x:=next_x
   for scan in range(10):
    var mid:float=(safe_x+blocked_x)*0.5
    if _floor_at(mid+side*16)>=old.y-allowance:safe_x=mid
    else:blocked_x=mid
   next_x=safe_x
 hero.x = next_x
 vertical_speed += GRAVITY * delta
 var next_y := hero.y + vertical_speed * delta
 var terrain_y:=_floor_at(hero.x)
 var ground_follow:=grounded and vertical_speed>=0 and absf(terrain_y-old.y)<18
 if ground_follow:
  next_y=terrain_y
  vertical_speed=0
 var landing_y := _floor_at(hero.x)
 var landed_rock: Rect2 = Rect2()
 for solid in _solids():
  if hero.x + 17 <= solid.position.x or hero.x - 17 >= solid.end.x:
   continue
  if vertical_speed >= 0 and old.y <= solid.position.y + 0.1 and next_y >= solid.position.y:
   if solid.position.y < landing_y:
    landing_y = solid.position.y
    landed_rock = solid if route_rocks.has(solid) else Rect2()
  elif not route_platforms.has(solid) and vertical_speed < 0 and old.y - 96 >= solid.end.y - 0.1 and next_y - 96 < solid.end.y:
   next_y = solid.end.y + 96
   vertical_speed = 0
 var was_grounded := grounded
 grounded = false
 if vertical_speed >= 0 and old.y <= landing_y + 0.1 and next_y >= landing_y:
  next_y = landing_y
  vertical_speed = 0
  grounded = true
  if landed_rock.size.x>0:
   grounded = false
   var slide := signf(hero.x-landed_rock.get_center().x)
   if absf(horizontal_speed)>1:
    slide = signf(horizontal_speed)
   if slide==0:
    slide = -facing
   hero.x += slide*maxf(absf(horizontal_speed),180)*delta
  if not was_grounded and landing_timer<=0:
   landing_timer = 0.12
   audio.play("platform" if route_platforms.any(func(platform): return absf(platform.position.y-next_y)<1) else "land")
 if ground_follow and vertical_speed==0:grounded=true
 hero.y = next_y
 var creek:=_stream_at(hero.x)
 if creek.y>creek.x and hero.y>FLOOR_Y+34.0:
  _fall_in_water(creek)
  return
 if hero.y > FLOOR_Y + 450:
  hp = 0
  deaths += 1
  phase = Phase.LOST
  audio.play("hurt")
  _show_panel("Овраг", "Разбегись и прыгни у края. Из глубокого оврага можно подняться по склону.\n\nНайденные припасы сохранятся.", "Повторить путь")

func _decor_clear(x: float, half_width: float = 20.0) -> bool:
 for gap in route_gaps:
  if x + half_width > gap.x and x - half_width < gap.y:
   return false
 return true

func _elder_x() -> float:
 var home:float=stage.get("elder_x",390.0)
 return home-70*smoothstep(0,1,clampf((elapsed-elder_started_at)/1.35,0,1)) if elder_started_at>=0 else home

func _draw_layout_decor() -> bool:
 for x in stage.get("checkpoints",[]):
  if x>=camera_x-50 and x<=camera_x+get_viewport_rect().size.x+50:
   art.cairn(self,Vector2(x-camera_x,_floor_at(x)),x<=checkpoint_x,clock)
 for index in range(route_supplies.size()):
  if not collected_supplies.has(index):
   art.supply(self, route_supplies[index] - Vector2(camera_x, 0), clock)
 if not stage.has("decor"):
  return false
 for entry in stage.decor:
  if entry.name=="yurt": continue
  var at: Vector2 = entry.at
  if at.x<camera_x-500 or at.x>camera_x+1800:
   continue
  if entry.name in ["rock","tree","dead_tree"] and not Land.clear_of_yurts(at.x,entry.size.x*0.5,yurt_spans):
   continue
  if entry.name not in ["banner","crate","tumbleweed"] and (int(entry.get("platform",-1))>=0 or _decor_clear(at.x, float(entry.get("clearance", entry.size.x * 0.5)))):
   at.y = _floor_at(at.x)
   var support:int=int(entry.get("platform",-1))
   if support>=0 and support<route_platforms.size():
    at=route_platforms[support].position+Vector2(entry.get("offset",0.0),0)
   art.prop(self, entry.name, at - Vector2(camera_x, 0), entry.size)
 return true

func _draw_scenic_rocks() -> void:
 for rock in route_rocks:
  var x: float = rock.get_center().x
  if x<camera_x-160 or x>camera_x+1440:
   continue
  if Land.clear_of_yurts(x,rock.size.x*0.5,yurt_spans):
   art.scenic_rock(self,rock,camera_x,_floor_at(x))

func _refresh_npc() -> void:
 if is_instance_valid(npc_bubble):npc_bubble.hide()
 return

func _unused_npc_text() -> void:
 if not is_instance_valid(npc_bubble):
  return
 npc_bubble.visible = phase == Phase.EXPLORE and not paused and not lesson_open and not npc_passed and hero.x < _elder_x() + 75
 if not npc_bubble.visible:
  return
 var lines := ["Держи путь вправо. Перед краем оврага прыгни!", "Держись тропы. Не пропусти тренировочный манекен.", "Удар копья достаёт впереди. Подойди и бей J / G."]
 if chapter_number >= 3:
  lines = ["Через широкую пропасть иди по подвесным платформам.", "Перед прыжком выбери место приземления.", "Пережди выпад противника и отвечай точным ударом."]
 if chapter_number == 1 and Kazakh.enabled:
  lines = Kazakh.ELDER_TIPS
 npc_text.text = _kk("Старейшина") + "\n" + lines[int(elapsed / 4.0) % lines.size()]
 npc_bubble.position = Vector2(clampf(_elder_x() - camera_x - 150, 15, 905), 245)

func _tick_boar(delta: float) -> void:
 boar_timer -= delta
 boss_stun_wall = maxf(0.0, boss_stun_wall - delta)
 var enraged := boar_hp <= boss_max_hp / 2
 var left_wall := ARENA_START + 70
 var right_wall := WORLD_END - 170
 match boar_state:
  "approach":
   if absf(hero.x-boar.x)>1:boar_facing=signf(hero.x-boar.x)
   boar.x = move_toward(boar.x, hero.x - boar_facing * 98.0, 245 * delta)
   if absf(boar.x - hero.x) < 430:
    boar_state = "windup"
    boar_timer = stage.windup * (0.64 if enraged else 0.80)
    charge_direction = boar_facing
  "windup":
   if boar_timer <= 0:
    boar_state = "charge"
    boar_timer = 3.2
    boar_facing = charge_direction
    audio.play("charge")
  "charge":
   # The charge only ends against the trees at the edge of the clearing.
   # Jump over it and the boar rams the trunk and is dazed.
   boar.x += charge_direction * stage.speed * (1.55 if enraged else 1.4) * delta
   if fmod(boar_timer, 0.08) < delta:
    _hoof_dust(boar, charge_direction)
   if boar.x <= left_wall or boar.x >= right_wall or boar_timer <= 0:
    var rammed := boar.x <= left_wall or boar.x >= right_wall
    boar.x = clampf(boar.x, left_wall, right_wall)
    if rammed:
     boar_state = "stunned"
     boar_timer = 1.7 if enraged else 2.2
     boss_stun_wall = 0.5
     shake = 12
     hitstop = maxf(hitstop, 0.12)
     audio.play("break")
     _burst(boar + Vector2(charge_direction * 95, -80), Color("8fa65a"), 14)
     _burst(boar + Vector2(charge_direction * 95, -40), Color("7a5a3a"), 8)
     _notice("Кабан оглушён! Бей серией: J J J")
    else:
     boar_state = "recover"
     boar_timer = stage.recover * (0.62 if enraged else 0.76)
  "stunned":
   if boar_timer <= 0:
    boar_state = "recover"
    boar_timer = 0.35
  "recover", "stagger":
   if boar_timer <= 0:
    boar_state = "approach"
 # Bodies are solid: a charge that meets a grounded hero stops on him.
 var hero_low := hero.y > FLOOR_Y - BOSS_CLEARANCE
 if boar_state == "charge" and hero_low and absf(hero.x - boar.x) < 98.0 and signf(hero.x - boar.x) == charge_direction:
  if invulnerable <= 0:
   hurt_from_x = boar.x
   _hurt()
  boar.x = clampf(hero.x - charge_direction * 98.0, left_wall, right_wall)
  boar_state = "recover"
  boar_timer = stage.recover * 0.7
 elif hero_low and boar_state != "charge" and absf(hero.x - boar.x) < 98.0:
  var side := signf(boar.x - hero.x)
  if side == 0.0: side = -boar_facing
  boar.x = clampf(hero.x + side * 98.0, left_wall, right_wall)

func _hurt() -> void:
 hp -= 1
 heal_timer = 0
 damage_taken += 1
 invulnerable = 1.4
 shake = 9
 audio.play("hurt")
 _burst(hero - Vector2(0, 55), Color("ef9269"), 12)
 var away := signf(hero.x - boar.x)
 if away == 0:
  away = -boar_facing
 hero.x = clampf(hero.x + away * 80, ARENA_START + 40 if phase == Phase.FIGHT else 50, WORLD_END - 80)
 if hp <= 0:
  phase = Phase.LOST
  deaths += 1
  _show_panel("Поднимись, Ерасыл","Перепрыгни бросок кабана и отвечай копьём. K — удерживать для бега.","Повторить бой")

func _win() -> void:
 if victory_timer>=0:
  return
 defeated_at=clock
 defeated_enemies["boar_boss"] = true
 boar_state="down"
 victory_timer=0.0
 finish_start_x=hero.x
 if absf(boar.x-hero.x)>2:facing=signf(boar.x-hero.x)
 finish_contact_x=boar.x+boar_facing*8.0-facing*133.0
 _reset_stride()
 attack_timer=0
 super_timer=0
 hit_flash=0
 shake=0
 victory_line=_kk("Это моё первое сражение. Я победил и спас табун.")
 phase=Phase.CINEMATIC
 _clear_input()

func _finish_level() -> void:
 phase=Phase.OUTRO
 lens=1.0
 scale=Vector2.ONE
 position=Vector2.ZERO
 base_position=Vector2.ZERO
 completed=true
 dialog_index=0
 if best_time<=0 or elapsed<best_time:
  best_time=elapsed
 _save_progress()
 _show_dialog(_outro_lines())

func _tick_cinematic(dt:float) -> void:
 if victory_timer>=0:
  var prev:=victory_timer
  victory_timer+=dt
  var ready:=finish_contact_x-facing*16.0
  var old_x:=hero.x
  if victory_timer<SPEAR_SET:
   hero.x=lerpf(finish_start_x,ready,smoothstep(0,SPEAR_SET,victory_timer))
  else:
   hero.x=lerpf(ready,finish_contact_x,smoothstep(SPEAR_SET,SPEAR_CONTACT,victory_timer))
  _step_stride(dt,absf(hero.x-old_x),false,true)
  hero.y=_floor_at(hero.x)
  if prev<SPEAR_CONTACT and victory_timer>=SPEAR_CONTACT:
   audio.play("hit")
   _burst(Vector2(finish_contact_x+facing*123.0,hero.y-59),Color("e5bd7b"),4)
  if prev<1.55 and victory_timer>=1.55:audio.play("win")
  if victory_timer>=4.5:
   _finish_level()
 elif chapter_number==1:
  horse_event+=dt
  var old_x:=hero.x
  hero.x=move_toward(hero.x,maxf(hero.x,ARENA_START+40),dt*SPEED)
  hero.y=_floor_at(hero.x)
  facing=1
  _step_stride(dt,hero.x-old_x,false,true)
  var contact_x:=_herd_start()-HERD_CONTACT
  if not horse_fled:
   charge_speed=move_toward(charge_speed,365.0,730.0*dt)
   boar.x=move_toward(boar.x,contact_x,dt*charge_speed)
   boar.y=_floor_at(boar.x)
   boar_state="charge"
   boar_facing=1
   if is_equal_approx(boar.x,contact_x):
    herd_contact_at=horse_event
    horse_fled=true
    audio.play("hit")
    audio.play("horse")
    _burst(Vector2(boar.x+82,boar.y-64),Color("d9b58a"),7)
  else:
   var since:=horse_event-herd_contact_at
   boar.x=contact_x-14.0*smoothstep(0.0,0.25,since)
   boar.y=_floor_at(boar.x)
   boar_state="recover"
   if since>0.8: boar_facing=-1
   if since>=2.5 and not stride_moving:
    phase=Phase.FIGHT
    boar_state="approach"
    _begin_faceoff()

func _herd_start() -> float:
 return float(stage.boss_spawn.x)+HERD_LEAD

func _herd_distance(seconds:float) -> float:
 var t:=maxf(0,seconds)
 var accel_time:=minf(t,0.78)
 return 0.5*700.0*accel_time*accel_time+546.0*maxf(t-0.78,0.0)

func _draw_horse_scene() -> void:
 if horse_fled and herd_contact_at<0: return # Checkpoint retry after the herd has escaped.
 for i in range(3):
  var since:=horse_event-herd_contact_at-i*0.21 if horse_fled else -1.0
  var flee:=_herd_distance(since)
  var x:float=_herd_start()+HERD_OFFSETS[i]+flee
  var p:=Vector2(x-camera_x,_floor_at(x))
  if p.x<-220 or p.x>1500:
   continue
  var row:=2 if since>=0 and since<.35 else 1 if flee>1.0 else 0
  var step:=clampf(since*6/.35,0,5.999) if row==2 else fposmod(flee*6/160,6)
  CharacterFrames.Cast.paint(self,"herd",row,step,p,1,1.21)

func _draw_victory_line() -> void:
 if victory_timer<0 or victory_timer>4.5 or (chapter_number==1 and victory_timer<1.68):
  return
 var p:=hero-Vector2(camera_x,0)
 var box:=Rect2(clampf(p.x-230,20,790),p.y-(275 if _is_mounted() else 225),465,64)
 draw_style_box(_style(Color("173b3a"),Color("edcf88")),box)
 draw_colored_polygon(PackedVector2Array([Vector2(p.x-9,box.end.y),Vector2(p.x+9,box.end.y),p-Vector2(0,135)]),Color("173b3a"))
 draw_multiline_string(preload("res://scripts/ui/pixel_ui.gd").font(),box.position+Vector2(16,25),_kk(victory_line),HORIZONTAL_ALIGNMENT_LEFT,430,16,-1,Color("fff2ce"))

func _show_results() -> void:
 var stars := 1 + int(collected.size() >= route_charms.size()*0.65) + int(deaths == 0)
 var title: String = "Вернёмся сильнее" if chapter_number == 5 else _kk("Уровень %d завершён") % chapter_number
 _show_panel(title,_kk("%s\n\nНаграды: %d / 3 · Время: %s\nНаходки: %d · Поражений: %d\n\n%s") % [_kk(stage.title),stars,_time(elapsed),collected.size(),deaths,"Отряд отступил. Память о поединке останется с воинами." if chapter_number == 5 else _kk("Демо-версия: вторая глава пройдена. Продолжение — скоро!") if level_one_only() and chapter_number >= 2 else _kk("Новая глава открыта на карте пути.")],"На карту пути")
 if not ResourceLoader.exists("res://scenes/campaign_map.tscn"):
  primary.text=_kk("Повторить уровень")
 secondary.hide()

func _story_markup(text: String) -> String:
 var formatted := text.replace("[","\uff3b").replace("]","\uff3d")
 for word in ["Ерасыл","Кабанбай","Старейшина","Зайсан","Аягоз"] + Kazakh.NAMES:
  formatted = formatted.replace(word,"[color=#f2c25b][b]"+word+"[/b][/color]")
 for word in ["Прыжок","прыжок","копьё","Копьё","Бег","Пробел","Shift"] + Kazakh.CONTROLS:
  formatted = formatted.replace(word,"[color=#92d3c1]"+word+"[/color]")
 return "[center]"+formatted+"[/center]"

func _control_unlocked(action: String) -> bool:
 if chapter_number!=1 or phase not in [Phase.EXPLORE,Phase.FIGHT]:
  return true
 match action:
  "jump": return training_stage>=2
  "attack": return training_stage>=3
  "run": return training_stage>=4
  "power": return training_stage>=5
 return true

func _lesson(stage_number: int, target: String, title: String, text: String) -> void:
 training_stage = stage_number
 lesson_open = true
 lesson_target=target
 stride_moving=false
 _show_panel(title,text,"Продолжить")
 lesson_arrow.hide()
 audio.play("tutorial")

func _tutorial_step() -> void:
 if chapter_number!=1 or phase!=Phase.EXPLORE or lesson_open:
  return
 if training_stage==0:
  training_stage=1
 elif training_stage==1 and hero.x>=470:
  _lesson(2,"jump","Прыжок","Впереди склон. Нажми кнопку со стрелкой вверх или пробел, чтобы прыгнуть.")
 elif training_stage==2 and tutorial.jump and hero.x>=1190:
  _lesson(3,"attack","Серия копьём","Нажми удар три раза подряд: два быстрых укола и размашистый удар, который отбрасывает врага. Разбей чучело полной серией.")
 elif training_stage==3 and dummy_hp<=0:
  _lesson(4,"run","По следам табуна","Сдвинь джойстик до края, чтобы побежать. На клавиатуре удерживай K вместе с направлением.")
 elif training_stage==4 and tutorial.run and hero.x>=1530:
  _lesson(5,"power","Клинок батыра","Точные удары заряжают круглую кнопку. Когда она заполнится, нанеси особый удар — он сбивает с ног любого кабана.")
 elif training_stage==5 and super_used:
  training_stage=6
  _notice("Найди табун по следам. В камышах прячутся кабаны!")

func _notice(text: String) -> void:
 banner_text = _kk(text)
 banner_timer = 3.2

func _time(seconds: float) -> String:
 return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]

func _refresh_ui() -> void:
 _refresh_npc()
 var active := phase in [Phase.EXPLORE, Phase.FIGHT]
 player_hud.visible = active
 var arena:=_boss_present()
 player_hud.update_status(hp,MAX_HP)
 rival_hud.visible=arena
 rival_hud.update_status(boar_hp,boss_max_hp)
 fight_call.visible=arena and countdown>0.0 and not paused
 if fight_call.visible:
  fight_call.text=[_kk("СРАЖАТЬСЯ!"),"3","2","1"][clampi(ceili(countdown/0.8)-1,0,3)]
  fight_call.modulate.a=0.7+0.3*minf(1.0,fposmod(countdown,0.8)*6.0)
 sound_button.offset_top=84 if arena else 18
 sound_button.offset_bottom=sound_button.offset_top+55
 pause_button.offset_top=sound_button.offset_top
 pause_button.offset_bottom=sound_button.offset_bottom
 chapter_banner.visible = active and not arena and not exploration.inside
 var chapter_goal := _kk("Защити табун") if phase == Phase.FIGHT and chapter_number == 1 else _kk(str(stage.get("hook", "Следуй по тропе")))
 if chapter_number==1 and training_stage>=6 and not arena:
  chapter_goal=_kk("По следу табуна   %d / %d") % [found_tracks.size(),herd_tracks.size()]
 chapter_banner.set_objective(chapter_number, chapter_goal)
 lesson_hint.visible=false
 lesson_arrow.visible=lesson_hint.visible
 hud.text = "ЕРАСЫЛ"
 loot_label.text = _kk("Асыки  %d") % collected.size() if chapter_number==1 else _kk("Асыки  %d     Враги  %d / %d") % [collected.size(),defeated_enemies.size(),_enemy_total()]
 objective.text = _kk("ГЛАВА I  /  Защити табун" if phase == Phase.FIGHT else "ГЛАВА I  /  Найди лошадей у реки >")
 if phase == Phase.FIGHT:
  hint.text = {"approach": "Держи дистанцию. Кабан готовится к броску.", "windup": "СЕЙЧАС БРОСОК! Прыжок — пробел · Бег — K", "charge": "УКЛОНЯЙСЯ!", "recover": "АТАКУЙ СБОКУ! Копьё — J", "stagger": "Есть попадание! Отойди и приготовься к броску."}.get(boar_state, "")
  hint.text = _kk(hint.text)
 elif hero.x < 800:
  hint.text = _kk("Шаг: A / D · Бег: K + направление · Суперудар: L · собирай асыки")
 elif hero.x < 1200:
  hint.text = _kk("Прыжок: Пробел. Беги вдоль тропы к мишени.")
 elif hero.x < 1650:
  hint.text = _kk("Потренируй копьё на мишени: J · 3 попадания")
 elif hero.x < 3100:
  hint.text = _kk("Следуй по тропе к табуну.")
 else:
  hint.text = _kk("Следуй к табуну > Контрольная точка перед боем")
 boss_label.text = _kk("КАБАН    %d / %d") % [maxi(0, boar_hp), boss_max_hp]
 controls.visible = active and not paused and not lesson_open and countdown<=0.0 and elder_intro<=0.0 and drink_time<=0.0
 hud.visible = false
 loot_label.visible = active and not paused
 objective.visible = false
 hint.visible = false
 pause_button.visible = active
 sound_button.visible = active
 sound_button.text = _kk("ВЫКЛ" if muted else "ЗВУК")
 sound_button.tooltip_text = _kk("Звук: включить / выключить (M)")
 boss_label.visible = false
 if banner_shown != banner_text:
  banner_shown = banner_text
  # Break long notices ourselves (no autowrap), so the plaque hugs the text.
  var rows := preload("res://scripts/ui/pixel_ui.gd").wrap_lines(banner_text, 712.0, 16)
  var text_width := 0.0
  for row in rows:
   text_width = maxf(text_width, banner.get_theme_font("font").get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
  var box_width := text_width + 48.0
  banner.text = "\n".join(rows)
  banner.size = Vector2(box_width, 0)
  banner.position = Vector2(roundf(640.0 - box_width * 0.5), 96)
 banner.visible = active and countdown<=0.0 and banner_timer > 0 and not lesson_open and not exploration.inside
 for action in action_buttons:
  action_buttons[action].visible = _control_unlocked(action)
  action_buttons[action].charge_ratio = (float(super_charge_hits)/float(SUPER_REQUIRED_HITS)) if action=="power" else 1.0
  action_buttons[action].modulate = Color.WHITE

func _burst(at: Vector2, color: Color, count: int) -> void:
 for i in range(count):
  var angle := TAU * i / count
  particles.append({"p": at, "v": Vector2(cos(angle), sin(angle)) * (65 + i * 13), "life": 0.45, "color": color})

func _hoof_dust(foot:Vector2,dir:float)->void:
 for i in range(3):
  particles.append({"p":foot+Vector2(-dir*(25+i*4),-4),"v":Vector2(-dir*(38+i*11),-27-i*6),"life":.23+i*.04,"color":Color("c2a178"),"dust":true})

func _tick_particles(delta: float) -> void:
 for i in range(particles.size() - 1, -1, -1):
  particles[i].life -= delta
  particles[i].p += particles[i].v * delta
  if particles[i].get("dust",false):
   particles[i].v.y+=130*delta
   particles[i].color.a=clampf(particles[i].life*2.8,0.0,.75)
  else:
   particles[i].v.y += 450 * delta
  if particles[i].life <= 0:
   particles.remove_at(i)

func _draw() -> void:
 texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 if phase in [Phase.INTRO,Phase.OUTRO]:
  if chapter_number==1:
   story_director.draw(self,phase==Phase.OUTRO,dialog_index,clock-story_line_at,clock)
  else:
   chapter_screen.draw_story(self,0 if phase==Phase.INTRO else 2,clock,true)
  return
 var size := get_viewport_rect().size
 var margin:=_view_margin()
 if margin>0.0:
  # Zoomed out: the far panorama stays screen-sized instead of shrinking.
  draw_set_transform(-position/lens,0.0,Vector2.ONE/lens)
 else:
  draw_set_transform(Vector2.ZERO)
 art.background(self,camera_x,size,chapter_number,WORLD_END)
 art.lakeside(self,stage.get("scenic_lakes",[]),camera_x,clock)
 art.settlement(self,camera_x,stage)
 draw_set_transform(Vector2(-margin,0.0))
 art.ground(self,camera_x-margin,size.x+margin*2.0,FLOOR_Y,route_gaps,route_depths,stage.get("doors",[]))
 draw_set_transform(Vector2.ZERO)
 _draw_streams()
 for platform_rect in route_platforms:
  art.platform(self, platform_rect, camera_x, chapter_number, route_depths)
 if not _draw_layout_decor():
  for x in [830.0, 2200.0, 3310.0, 5070.0]:
   if not _decor_clear(x, 50):
    continue
   art.prop(self, "tree", Vector2(x - camera_x, FLOOR_Y), Vector2(160, 247))
  for x in [610.0, 1580.0, 3040.0, 3570.0]:
   if not _decor_clear(x, 32):
    continue
   art.prop(self, "reeds", Vector2(x - camera_x, FLOOR_Y), Vector2(65, 96))
  for x in [760.0,1200.0,1700.0,2400.0,3100.0,3800.0,5200.0]:
   if _decor_clear(x,22):
    art.prop(self,"grass_tuft",Vector2(x-camera_x,FLOOR_Y),Vector2(44,28))
 _draw_elder(Vector2(_elder_x() - camera_x, FLOOR_Y))
 _draw_scenic_rocks()

 for i in range(route_charms.size()):
  if not collected.has(i):
   art.asyk(self, route_charms[i] - Vector2(camera_x, 0), i)
 if dummy_hp>0:
  art.prop(self,"practice_dummy",Vector2(1410-camera_x,FLOOR_Y),Vector2(105,145))
  if training_stage==3 and not lesson_open:
   var finger:=Vector2(1410-camera_x,FLOOR_Y-180+sin(clock*6)*5)
   draw_circle(finger,10,Color("73512f"))
   draw_line(finger-Vector2(0,20),finger+Vector2(0,13),Color("fff1cd"),9,true)
   draw_colored_polygon(PackedVector2Array([finger+Vector2(-10,7),finger+Vector2(0,24),finger+Vector2(10,7)]),Color("fff1cd"))
 for span in stage.spikes:
  art.spikes(self,span,camera_x,FLOOR_Y)
 _draw_horse_scene()
 if training_stage>=6:
  for i in range(herd_tracks.size()):
   var x:=herd_tracks[i]-camera_x
   if x < -90 or x > size.x+90: continue
   for hoof in range(5):
    var foot:=Vector2(x+(hoof-2)*18,_floor_at(herd_tracks[i])+(3 if hoof%2 else 0))
    draw_arc(foot-Vector2(0,1),5,0.0,PI,6,Color("553d2a"),3)
    draw_line(foot-Vector2(3,0),foot-Vector2(2,3),Color("b48c58"),2)
   if not found_tracks.has(i):
    var cue:=Vector2(x,FLOOR_Y-27+sin(clock*3)*2)
    draw_colored_polygon(PackedVector2Array([cue+Vector2(0,-5),cue+Vector2(4,0),cue+Vector2(0,5),cue+Vector2(-4,0)]),Color("f8ce7c"))
 _draw_actors()
 if victory_timer>=0:
  _draw_boar(boar-Vector2(camera_x,0))
  _draw_hero(hero-Vector2(camera_x,0))
 else:
  _draw_hero(hero-Vector2(camera_x,0))
  _draw_boar(boar-Vector2(camera_x,0))
 _draw_super_strike(self, hero - Vector2(camera_x, 0), false)
 _draw_swing_trail(self, hero - Vector2(camera_x, 0))
 for particle in particles:
  var p: Vector2 = particle.p - Vector2(camera_x, 0)
  draw_rect(Rect2(p, Vector2(5, 5)), particle.color)
 draw_set_transform(Vector2.ZERO)
 _draw_victory_line()
 draw_rect(Rect2(0,584,size.x,maxf(0,size.y-584)),Color(0.02,0.05,0.03,0.14))
 if fade_in>0.0:
  fade_in=maxf(0.0,fade_in-get_process_delta_time())
  draw_rect(Rect2(Vector2(-200,-200),size+Vector2(400,400)),Color(0,0,0,fade_in/0.7))
 if (phase not in [Phase.EXPLORE, Phase.FIGHT] and victory_timer<0) or paused:
  draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.07, 0.1, 0.38))

## Subclasses draw extra actors (reed ambush boars) behind the hero.
func _draw_actors() -> void:
 pass

## Motion streaks of the spear during the hit window of each combo swing.
func _draw_swing_trail(canvas:CanvasItem, foot:Vector2) -> void:
 if not _combo_enabled() or attack_timer<=0.0 or combo_step<=0 or empowered:
  return
 var swing:=_swing()
 var t:=_swing_progress()
 var a:float=swing.active.x-0.06
 var b:float=swing.active.y+0.10
 if t<a or t>b:
  return
 var k:=(t-a)/(b-a)
 var alpha:=sin(PI*k)
 var s:float=CharacterFrames.Cast.HERO_SCALE[chapter_number-1]
 var chest:=foot+Vector2(facing*40*s,-92*s)
 if combo_step<COMBO.size():
  # Jabs: two straight speed lines along the thrust.
  for i in range(2):
   var y:=-6.0+i*12.0
   var from:=chest+Vector2(facing*20*s,y)
   var to:=chest+Vector2(facing*(120+30*k)*s,y*0.5)
   canvas.draw_line(from,to,Color(1,0.97,0.86,alpha*(0.75-i*0.3)),3.0-i,true)
 else:
  # Finisher: a broad wedge of light along the thrust plus radiating streaks.
  var tip:=chest+Vector2(facing*(150+60*k)*s,4*s)
  var tail:=chest-Vector2(facing*10*s,0)
  var half:=(18.0-10.0*k)*s
  canvas.draw_colored_polygon(PackedVector2Array([tail+Vector2(0,-half),tip,tail+Vector2(0,half)]),Color(1,0.86,0.45,alpha*0.55))
  canvas.draw_line(tail,tip,Color(1,1,0.92,alpha),3.0,true)
  for i in range(3):
   var ang:=(i-1)*0.5
   var from:=tip-Vector2(facing*8,0)
   canvas.draw_line(from,from+Vector2(facing*cos(ang),sin(ang))*(26+20*k)*s,Color(1,0.95,0.7,alpha*0.8),2.0,true)

func _draw_elder(p:Vector2)->void:
 if elder_started_at<0 or p.x< -180 or p.x>1460:return
 var direction:float=-1.0 if hero.x<_elder_x() else 1.0
 var time:=maxf(0,elapsed-elder_started_at)
 if time<1.35:
  var distance:=70.0*smoothstep(0,1,time/1.35)
  CharacterFrames.Cast.paint(self,"elder",3,fposmod(distance*6/48,6),p,-1,.80)
  return
 var cycle:=fmod(time-1.35,6.8)
 var clip:="talk" if cycle<3.4 else "point"
 # Raise and lower the same staff before the next gesture starts.
 var amount:=sin(PI*fmod(cycle,3.4)/3.4)
 character_frames.pose(self,"elder",clip,amount*5.45,p,direction)

func _draw_hero(p:Vector2)->void:
 if chapter_number==1 and phase==Phase.CINEMATIC and victory_timer>=0 and victory_timer<1.65:
  var extension:=lerpf(.0,3.35,smoothstep(SPEAR_SET,SPEAR_CONTACT,victory_timer))
  var pose:=lerpf(extension,5.99,smoothstep(SPEAR_RELEASE,1.58,victory_timer))
  _shadow(p,31)
  if victory_timer<SPEAR_SET and stride_moving:
   character_frames.pose(self,"hero","run",run_clock*6,p,facing)
  else:
   var col:=clampi(floori(pose*2),0,11)
   var inset:=22.0*smoothstep(SPEAR_CONTACT-.08,SPEAR_CONTACT,victory_timer)*(1-smoothstep(SPEAR_RELEASE,SPEAR_RELEASE+.12,victory_timer))
   var size:=Vector2(288,192)
   draw_set_transform(p.round(),0,Vector2(facing,1)*CharacterFrames.Cast.HERO_SCALE[0])
   # The foreground overlaps the very end of the blade at contact.
   var visible_width:=288.0 if inset==0 else 267.0-inset
   var extent:=Vector2(visible_width,size.y)
   draw_texture_rect_region(CharacterFrames.Cast.sheet("spear-finish"),Rect2(-CharacterFrames.Cast.SOLE,extent),Rect2(Vector2(col*size.x,0),extent))
   draw_set_transform(Vector2.ZERO)
  return
 if exploration.collapsing:
  _paint_drop(self,p,_breakthrough_pose())
  return
 if grounded and hp>0:
  _shadow(p,31)
 _paint_hero(self,p,grounded,vertical_speed,_foot_jump())

func _breakthrough_pose()->float:
 if exploration.collapse_time<exploration.CRACK_TIME:
  return exploration.collapse_time/exploration.CRACK_TIME
 return lerpf(1.0,2.0,clampf((hero.y-FLOOR_Y)/150.0,0,1))

func _paint_drop(canvas:CanvasItem,foot:Vector2,phase_step:float)->void:
 var age_row:=0 if chapter_number==1 else 1 if chapter_number<=3 else 2
 CharacterFrames.Cast.paint(canvas,"breakthrough",age_row,phase_step,foot,facing,CharacterFrames.Cast.HERO_SCALE[chapter_number-1])

func _paint_hero(canvas:CanvasItem,p:Vector2,on_floor:bool,vy:float,jump_speed:float)->void:
 if drink_time>0.0 and hp>0:
  var age:=0 if chapter_number==1 else 1 if chapter_number<=3 else 2
  CharacterFrames.Cast.paint(canvas,"kumys-drink",age,CharacterFrames.action_step(drink_time,.85),p,facing,CharacterFrames.Cast.HERO_SCALE[chapter_number-1])
  return
 if hp<=0:
  if death_at<0:death_at=clock
  var age_row:=0 if chapter_number==1 else 1 if chapter_number<=3 else 2
  CharacterFrames.Cast.paint(canvas,"fallen",age_row,minf((clock-death_at)*7,5.999),p,facing,CharacterFrames.Cast.HERO_SCALE[chapter_number-1])
  return
 var clip:="idle"
 var step:=5.0*(0.5-0.5*cos(clock*2.8))
 var tint_now:=Color("ffe3c9") if invulnerable>1.05 else Color.WHITE
 if chapter_number==1 and _paint_youth(canvas,p,on_floor,tint_now):
  return
 if super_timer>0 and empowered:
  # Super uses the same grounded spear motion as the regular attack; the
  # stronger hit is communicated by the impact streaks drawn separately.
  clip="attack"
  step=CharacterFrames.action_step(super_timer,SUPER_EFFECT_TIME)
 elif attack_timer>0:
  clip="attack"
  step=CharacterFrames.action_step(attack_timer,0.30)
 elif not on_floor:
  clip="jump"
  step=clampf((vy+jump_speed)*3.0/jump_speed,0.0,5.999)
 elif invulnerable>1.10 and invulnerable<=1.35:
  clip="hurt"
  step=CharacterFrames.action_step(invulnerable-1.10,0.25)
 elif landing_timer>0 and not exploration.inside:
  clip="land"
  step=CharacterFrames.action_step(landing_timer,0.12)
 elif stride_moving:
  clip="run"
  step=run_clock*6.0
 var tint:=Color("ffe3c9") if invulnerable>1.05 else Color.WHITE
 character_frames.pose(canvas,"hero",clip,step,p,facing,tint)

## Young Erasyl's run: the sheet holds six distinct poses, each drawn twice,
## and the two halves of the stride bob unevenly, which read as a limp.
## Use one column per pose and even out the body's rise and fall.
const YOUTH_RUN_COLUMNS := [0, 2, 4, 6, 8, 10]
const YOUTH_RUN_LIFT := [1.0, -1.0, 1.0, -2.0, 2.0, -4.0]
## Combo key poses on the spear row: [swing progress, column, lean].
const YOUTH_SWINGS := [
 [[0.0, 3, -0.02], [0.14, 5, 0.0], [0.26, 7, 0.03], [0.64, 9, 0.01], [0.82, 11, 0.0]],
 [[0.0, 4, -0.03], [0.12, 6, 0.0], [0.24, 7, 0.05], [0.62, 8, 0.02], [0.82, 10, 0.0]],
 [[0.0, 1, -0.05], [0.14, 0, -0.08], [0.32, 3, -0.02], [0.38, 6, 0.04], [0.44, 7, 0.09], [0.78, 9, 0.03], [0.90, 11, 0.0]],
]

func _paint_youth(canvas:CanvasItem,p:Vector2,on_floor:bool,tint:Color) -> bool:
 var cast:=CharacterFrames.Cast
 var s:float=cast.HERO_SCALE[0]
 if attack_timer>0.0 and combo_step>0 and not empowered:
  var keys:Array=YOUTH_SWINGS[combo_step-1]
  var progress:=_swing_progress()
  var key:Array=keys[0]
  for entry in keys:
   if progress>=float(entry[0]):
    key=entry
  cast.paint(canvas,"youth",cast.HERO_ROWS["attack"],float(key[1])*0.5+0.01,p,facing,s,tint,float(key[2])*facing)
  return true
 if invulnerable>1.10 and invulnerable<=1.35 and on_floor:
  # Recoil without the frames where the spear leaves his hands.
  var k:=CharacterFrames.action_step(invulnerable-1.10,0.25)/6.0
  var col:int=[1,2,3,3,2,1][clampi(int(k*6.0),0,5)]
  cast.paint(canvas,"youth",cast.HERO_ROWS["hurt"],col*0.5+0.01,p,facing,s,tint,-0.06*facing)
  return true
 if on_floor and stride_moving and attack_timer<=0.0 and landing_timer<=0.0:
  var pose:=posmod(floori(run_clock*6.0),6)
  var lean:=0.045 if _held("run") else 0.02
  var foot:=p+Vector2(0,YOUTH_RUN_LIFT[pose]*s)
  cast.paint(canvas,"youth",cast.HERO_ROWS["run"],YOUTH_RUN_COLUMNS[pose]*0.5+0.01,foot,facing,s,tint,lean*facing)
  return true
 return false

func _draw_super_strike(canvas:CanvasItem,foot:Vector2,mounted:bool)->void:
 if super_timer<=0:return
 # The arm and blade belong to the regular attack pose. Add readable pixel
 # streaks at the moment of contact so the super feels stronger without a
 # second, mismatched character animation.
 var t:=1.0-super_timer/SUPER_EFFECT_TIME
 if t<0.40 or t>0.72:return
 var flash:=sin(PI*(t-.40)/.32)
 var tip:=foot+Vector2(facing*(138 if mounted else 92),-111 if mounted else -80)
 var ink:=Color(1,.88,.44,flash)
 for i in range(3):
  var span:=Vector2(facing*(18+10*i)*flash,-(7+9*i)*flash)
  var side:=Vector2(0,10+8*i)
  canvas.draw_line(tip-span-side,tip+span+side,ink,2.5,true)

func _draw_boar(p: Vector2) -> void:
 _shadow(p,60)
 var clip := "idle"
 var step := fposmod(clock*6,6.0)
 if boar_hp<=0:
  clip="down"
  step=clampf((victory_timer-SPEAR_RELEASE)*6.8,0,5.999)
  if victory_timer<SPEAR_CONTACT:
   clip="idle"
   step=0
 elif hit_flash>0:
  clip="hurt"
  step=character_frames.action_step(hit_flash,0.16)
 elif boar_state=="charge" or (phase==Phase.FIGHT and boar_state=="approach"):
  clip="run"
  step=boar_stride
 elif boar_state=="windup":
  clip="windup"
  step=character_frames.action_step(boar_timer,stage.windup)
 elif boar_state in ["recover","stagger","stunned"]:
  clip="recover"
 var boar_size := 1.14 if chapter_number == 1 else 1.0
 var tint:=Color(2.2,2.0,1.8) if hit_flash>0.08 else Color.WHITE
 if boar_state=="windup" and phase==Phase.FIGHT and int(clock*14.0)%2==0:
  tint=Color(1.5,1.05,0.9)
 var wobble:=0.0
 if boar_state=="stunned":
  wobble=sin(clock*9.0)*0.05
  if boss_stun_wall>0.0: p.x+=sin(clock*80.0)*4.0
 elif hit_flash>0.0:
  p.x+=3.0*(1.0 if int(hit_flash*60.0)%2==0 else -1.0)
 character_frames.pose(self,"boar",clip,step,p,boar_facing,tint,wobble,boar_size)
 if boar_state=="stunned" and phase==Phase.FIGHT:
  for i in range(4):
   var ang:=clock*4.5+TAU*i/4.0
   var star:=p+Vector2(cos(ang)*48,-150+sin(ang)*11)
   draw_colored_polygon(PackedVector2Array([star+Vector2(0,-7),star+Vector2(3,-2),star+Vector2(8,0),star+Vector2(3,2),star+Vector2(0,7),star+Vector2(-3,2),star+Vector2(-8,0),star+Vector2(-3,-2)]),Color("ffe27a"))
 if boar_state == "windup" and phase == Phase.FIGHT:
  draw_line(p + Vector2(0,-165),p + Vector2(0,-145),Color("ffdc77"),6)
  draw_circle(p + Vector2(0,-135),4,Color("ffdc77"))
  draw_line(p+Vector2(boar_facing*40,0),p+Vector2(boar_facing*230,0),Color(1,0.4,0.2,0.45),4)

func _shadow(p: Vector2, width: float) -> void:
 var points := PackedVector2Array()
 for i in range(20):
  var a := TAU * i / 20
  points.append(p + Vector2(cos(a) * width, sin(a) * 7 + 3))
 draw_colored_polygon(points, Color(0.03, 0.05, 0.03, 0.24))
