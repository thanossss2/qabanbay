extends SceneTree
## Renders chapter I cutscene beats, a reed ambush mid-emergence, a creek and
## the Zaysan flora stretches. Output folder: first user argument after "--".
const DT := 1.0 / 60.0
var out_dir := "res://docs/screenshots"

func _initialize() -> void:
 var args := OS.get_cmdline_user_args()
 if not args.is_empty():
  out_dir = args[0]
 call_deferred("run")

func shot(g, name: String) -> void:
 g._refresh_ui()
 g.queue_redraw()
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out_dir.path_join("story-%s.png" % name))

func run() -> void:
 var save := ConfigFile.new()
 save.set_value("settings", "muted", true)
 save.save("user://level_one.cfg")
 var g = load("res://scenes/main.tscn").instantiate()
 root.add_child(g)
 g.set_physics_process(false)
 g.audio.enabled = false
 g._restart(false)
 # Intro beats.
 g.phase = g.Phase.INTRO
 for line in range(3):
  g.dialog_index = line
  g._show_dialog(g.INTRO)
  for at in [1.2, 3.4]:
   g.clock = g.story_line_at + at
   await shot(g, "intro-%d-%d" % [line, int(at * 10)])
 # Outro beats.
 g.phase = g.Phase.OUTRO
 for line in range(3):
  g.dialog_index = line
  g._show_dialog(g.OUTRO)
  g.clock = g.story_line_at + 2.6
  await shot(g, "outro-%d" % line)
 g.panel.hide()
 # Gameplay: creek and flora stretches.
 g.phase = g.Phase.EXPLORE
 g.elder_intro = 0.0
 g.training_stage = 6
 g.lesson_open = false
 var creek: Vector2 = g.stage.streams[0]
 for spot in [["creek", creek.x - 300.0], ["dry-slope", 6900.0], ["badlands", 10700.0]]:
  g.hero = Vector2(spot[1], g.FLOOR_Y)
  g.camera_x = spot[1] - 560.0
  g.reeds.boars.clear()
  await shot(g, spot[0])
 # Ambush: let the reeds thrash and the first boar push out.
 var a: Dictionary = g.reeds.ambushes[1]
 g.hero = Vector2(a.zone.x + 300.0, g.FLOOR_Y)
 for f in range(40):
  g.invulnerable = 5.0
  g._physics_process(DT)
 await shot(g, "ambush-emerge")
 quit()
