extends SceneTree
## Renders chapter I combat moments: run cycle, combo swings, a reed ambush,
## a launched boar and the dazed boss. Output folder: first user argument
## after "--", or res://docs/screenshots.
const DT := 1.0 / 60.0
var out_dir := "res://docs/screenshots"

func _initialize() -> void:
 var args := OS.get_cmdline_user_args()
 if not args.is_empty():
  out_dir = args[0]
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
 g._refresh_ui()
 g.queue_redraw()
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out_dir.path_join("combat-%s.png" % name))

func run() -> void:
 var save := ConfigFile.new()
 save.set_value("settings", "muted", true)
 save.save("user://level_one.cfg")
 var g = spawn()
 # Run cycle: six poses on an open stretch of trail.
 g.hero = Vector2(2600, g.FLOOR_Y)
 g.keys[KEY_D] = true
 for i in range(6):
  for f in range(4):
   g._physics_process(DT)
  g.camera_x = g.hero.x - 430.0
  await shot(g, "run-%d" % i)
 g.keys.clear()
 # Reed ambush: open the second clearing and let the wave come out.
 var a: Dictionary = g.reeds.ambushes[1]
 g.hero = Vector2(a.zone.x + 300.0, g.FLOOR_Y)
 for f in range(150):
  g.invulnerable = 5.0
  g._physics_process(DT)
 await shot(g, "ambush")
 # Combo into the nearest boar; capture each swing at its hit window.
 for step in range(3):
  var target = null
  for b in g.reeds.boars:
   if b.hp > 0 and (target == null or absf(b.x - g.hero.x) < absf(target.x - g.hero.x)):
    target = b
  if target != null:
   g.hero.x = target.x - 110.0 * signf(target.x - g.hero.x if target.x != g.hero.x else 1.0)
   g.facing = signf(target.x - g.hero.x)
   target.state = "stalk"
   target.cool = 2.0
  g._queue_attack("attack")
  for f in range(30):
   g.invulnerable = 5.0
   g._physics_process(DT)
   if g.hitstop > 0.0:
    break
  await shot(g, "swing-%d" % (step + 1))
  for f in range(8):
   g._physics_process(DT)
 for f in range(10):
  g._physics_process(DT)
 await shot(g, "launch")
 g.queue_free()
 await process_frame
 # Boss: dodge the charge and let it ram the tree.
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
 await shot(b, "boss-stunned")
 # Wide framing: the boar charges toward the far edge while the hero stays back.
 b.boar_state = "charge"
 b.boar_timer = 3.0
 b.charge_direction = 1.0
 b.boar_facing = 1.0
 b.boar = Vector2(b.ARENA_START + 700.0, b.FLOOR_Y)
 b.hero = Vector2(b.ARENA_START + 150.0, b.FLOOR_Y)
 for f in range(150):
  b.invulnerable = 5.0
  b._physics_process(DT)
  if b.boar_state != "charge":
   break
 await shot(b, "boss-wide")
 quit()
