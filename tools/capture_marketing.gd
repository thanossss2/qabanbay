extends SceneTree
## Clean Full HD chapter I scenes for marketing: no HUD, no buttons, no panels.
## Usage: godot --path . -s tools/capture_marketing.gd -- <output folder>
const DT := 1.0 / 60.0
var out_dir := "res://docs/marketing"

func _initialize() -> void:
 var args := OS.get_cmdline_user_args()
 if not args.is_empty():
  out_dir = args[0]
 DirAccess.make_dir_recursive_absolute(out_dir)
 DisplayServer.window_set_size(Vector2i(1920, 1080))
 call_deferred("run")

func spawn():
 var g = load("res://scenes/main.tscn").instantiate()
 root.add_child(g)
 g.set_physics_process(false)
 g.audio.enabled = false
 g._restart(false)
 g.phase = g.Phase.EXPLORE
 g.elder_intro = 0.0
 g.training_stage = 6
 g.lesson_open = false
 g.panel.hide()
 return g

func shot(g, name: String) -> void:
 g.ui.visible = false
 g.panel.hide()
 g.banner_timer = 0.0
 for layer in g.get_children():
  if layer is CanvasLayer:
   layer.visible = false
 g.queue_redraw()
 for i in range(3):
  await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))

func run() -> void:
 var save := ConfigFile.new()
 save.set_value("settings", "muted", true)
 save.save("user://level_one.cfg")
 var g = spawn()
 await process_frame
 # Landscape beats along the shore.
 var spots := [["01_shore-trail", 2600.0], ["02_willows", 4300.0], ["03_creek", 6050.0], ["04_dry-slope", 6900.0], ["05_badlands", 10700.0]]
 for spot in spots:
  # A fresh level per shot keeps each frame at full daylight.
  g.queue_free()
  await process_frame
  g = spawn()
  await process_frame
  g.hero = Vector2(spot[1], g.FLOOR_Y)
  g.facing = 1.0
  g.camera_x = spot[1] - 560.0
  await shot(g, spot[0])
 # Reed ambush: boars burst out of the reeds.
 g.queue_free()
 await process_frame
 g = spawn()
 await process_frame
 var a: Dictionary = g.reeds.ambushes[1]
 g.hero = Vector2(a.zone.x + 300.0, g.FLOOR_Y)
 for f in range(150):
  g.invulnerable = 5.0
  g._physics_process(DT)
 await shot(g, "06_reed-ambush")
 for f in range(40):
  g.invulnerable = 5.0
  g._queue_attack("attack")
  g._physics_process(DT)
 await shot(g, "07_spear-combo")
 # Cutscenes without subtitles.
 g.phase = g.Phase.INTRO
 g.dialog_index = 0
 g._show_dialog(g.INTRO)
 g.clock = g.story_line_at + 5.0
 await shot(g, "08_intro-dawn")
 g.dialog_index = 1
 g._show_dialog(g.INTRO)
 g.clock = g.story_line_at + 2.6
 await shot(g, "09_intro-elder")
 g.phase = g.Phase.OUTRO
 for line in range(3):
  g.dialog_index = line
  g._show_dialog(g.OUTRO)
  g.clock = g.story_line_at + (2.0 if line == 0 else 3.0)
  await shot(g, "%02d_outro-%d" % [10 + line, line + 1])
 g.queue_free()
 await process_frame
 # Boss boar.
 var b = spawn()
 b.phase = b.Phase.FIGHT
 b.countdown = 0.0
 b.horse_fled = true
 b.horse_event = 6.0
 b.hero = Vector2(b.ARENA_START + 700.0, b.FLOOR_Y)
 b.boar = Vector2(b.ARENA_START + 500.0, b.FLOOR_Y)
 b.boar_state = "charge"
 b.charge_direction = -1.0
 b.boar_facing = -1.0
 b.boar_timer = 3.0
 b.camera_x = b.ARENA_START - 100.0
 for f in range(90):
  b._physics_process(DT)
 b.hero.x = b.boar.x + 150.0
 b.facing = -1.0
 await shot(b, "13_boss-boar-stunned")
 quit()
