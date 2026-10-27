extends SceneTree

var failures := 0
var checks := 0

func check(condition: bool, message: String) -> void:
 checks += 1
 if not condition:
  failures += 1
  push_error(message)

func _initialize() -> void:
 call_deferred("run")

func step(game, seconds: float) -> void:
 for i in range(int(seconds * 60)):
  game._tick(1.0 / 60)

func run() -> void:
 var game = load("res://scenes/main.tscn").instantiate()
 root.add_child(game)
 game.set_physics_process(false)
 game.audio.enabled = false
 check(game.phase == game.Phase.TITLE, "Title appears on launch")
 for i in range(4):
  game._advance()
 check(game.phase == game.Phase.EXPLORE and not game.panel.visible, "Intro leads to playable scene")
 await process_frame
 var right_touch := InputEventScreenTouch.new()
 right_touch.index = 0
 right_touch.pressed = true
 right_touch.position = game.action_buttons["right"].get_global_rect().get_center()
 game._input(right_touch)
 var jump_touch := InputEventScreenTouch.new()
 jump_touch.index = 1
 jump_touch.pressed = true
 jump_touch.position = game.action_buttons["jump"].get_global_rect().get_center()
 game._input(jump_touch)
 check(game._held("right") and game._held("jump"), "Two fingers move and jump together")
 right_touch.pressed = false
 game._input(right_touch)
 check(not game._held("right") and game._held("jump"), "Releasing one finger preserves other")
 jump_touch.pressed = false
 game._input(jump_touch)
 game.touch_actions.right = true
 step(game, 0.2)
 check(game.hero.x > 180, "Touch input moves hero")
 game._clear_input()
 var stopped: float = game.hero.x
 step(game, 0.2)
 check(game.hero.x == stopped, "Released input stops movement")
 game.touch_actions.jump = true
 step(game, 0.1)
 check(game.hero.y < game.FLOOR_Y, "Jump leaves ground")
 step(game, 1.0)
 check(game.hero.y == game.FLOOR_Y, "Holding jump does not auto-bounce")
 game._clear_input()
 game._toggle_pause()
 var old_elapsed: float = game.elapsed
 game._physics_process(0.1)
 check(game.paused and game.elapsed == old_elapsed and game.panel.visible, "Pause freezes gameplay")
 game._toggle_pause()
 game.hero.x = 950
 game.touch_actions.right = true
 step(game, 0.2)
 check(game.hero.x < 980, "Rock blocks ground movement")
 game.touch_actions.jump = true
 step(game, 0.65)
 check(game.hero.x > 1070, "Jump clears obstacle")
 game._clear_input()
 game.hero = Vector2(1290, game.FLOOR_Y)
 game.facing = 1
 game.touch_actions.attack = true
 step(game, 0.15)
 check(game.dummy_hp == 2, "Spear hits training target once per cooldown")
 step(game, 1.2)
 check(game.dummy_hp == 0, "Training target can be destroyed")
 game._clear_input()
 game.hero = Vector2(3500, game.FLOOR_Y)
 game.hp = 2
 step(game, 0.05)
 check(game.checkpoint and game.hp == 5, "Checkpoint restores health")
 game.hero.x = game.ARENA_START + 130
 step(game, 0.05)
 check(game.phase == game.Phase.ENCOUNTER, "Boss introduction pauses encounter")
 game._advance()
 check(game.phase == game.Phase.FIGHT, "Encounter starts fight on confirmation")
 game.boar.x = game.hero.x + 120
 game.boar_state = "windup"
 game.facing = 1
 game._attack()
 check(game.boar_hp == game.BOAR_MAX_HP, "Charging enemy cannot be brute-forced")
 game.boar_state = "recover"
 game._attack()
 check(game.boar_hp == game.BOAR_MAX_HP - 1, "Recovery exposes enemy to spear")
 game.boar.x = game.hero.x - 120
 game._attack()
 check(game.boar_hp == game.BOAR_MAX_HP - 1, "Spear cannot hit behind player")
 game.boar.x = game.hero.x + 20
 game.boar_state = "charge"
 game.boar_timer = 1.0
 game.invulnerable = 0
 game._tick_boar(0.001)
 check(game.hp == 4, "Charge contact damages player")
 game.boar.x = game.hero.x + 20
 game._tick_boar(0.001)
 check(game.hp == 4, "Damage grants invulnerability")
 game.hp = 1
 game.invulnerable = 0
 game._hurt()
 check(game.phase == game.Phase.LOST and game.deaths == 1, "Lethal damage shows retry")
 game.collected[0] = true
 game._advance()
 check(game.hp == 5 and game.boar_hp == game.BOAR_MAX_HP and game.phase == game.Phase.FIGHT and game.collected.has(0), "Retry restores fight and preserves collectibles")

 # Walk the actual level with only held actions, no teleports or direct attacks.
 game._restart(false)
 var frames := 0
 while game.phase == game.Phase.EXPLORE and frames < 4000:
  game.touch_actions.right = true
  game.touch_actions.jump = (game.hero.x > 895 and game.hero.x < 1150) or (game.hero.x > 1845 and game.hero.x < 2110) or (game.hero.x > 2675 and game.hero.x < 2940)
  game.touch_actions.attack = game.hero.x > 1250 and game.hero.x < 1500
  game._tick(1.0 / 60)
  frames += 1
 print("Route ended at ", game.hero, " phase ", game.phase)
 check(game.phase == game.Phase.ENCOUNTER, "Full route is traversable with input alone")
 check(game.collected.size() == 6, "All six collectibles are reachable on the route")
 game._advance()
 var boss_frames := 0
 while game.phase == game.Phase.FIGHT and boss_frames < 18000:
  var distance: float = game.boar.x - game.hero.x
  game.touch_actions.clear()
  if game.boar_state in ["approach", "recover"]:
   if absf(distance) > 135:
    game.touch_actions["right" if distance > 0 else "left"] = true
   elif distance * game.facing <= 0:
    game.touch_actions["right" if distance > 0 else "left"] = true
   game.touch_actions.attack = true
  if game.boar_state == "windup":
   game.touch_actions.jump = game.boar_timer < 0.22
  game._tick(1.0 / 60)
  boss_frames += 1
 check(game.phase == game.Phase.OUTRO and game.hp > 0, "Boss is beatable through normal movement, jump and spear inputs")
 for i in range(3):
  game._advance()
 check(game.phase == game.Phase.WON and game.completed, "Outro leads to results and completion")
 print("Full-route run: %.1fs, %d HP, %d boss frames" % [game.elapsed, game.hp, boss_frames])
 game._advance()
 check(game.phase == game.Phase.EXPLORE and game.hero.x == 180 and game.collected.is_empty(), "Replay resets level state")
 print("Smoke: %d checks, %d failures" % [checks, failures])
 game.queue_free()
 quit(1 if failures else 0)
