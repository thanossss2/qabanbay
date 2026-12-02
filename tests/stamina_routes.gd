extends SceneTree

const DT := 1.0 / 60.0

func _initialize() -> void:
 call_deferred("run")

func run() -> void:
 for scene in ["main", "level_two", "level_three", "level_four", "level_five"]:
  var game = load("res://scenes/" + scene + ".tscn").instantiate()
  root.add_child(game)
  game.set_physics_process(false)
  game.audio.enabled = false
  game._restart(false)
  game.training_stage = 6
  game.touch_actions = {"right":true,"run":true}
  for frame in range(1800): game._step_stride(DT,4.0,true,true)
  assert(game._wants_to_sprint(1.0),"Holding the stick can sustain a run")
  game._refresh_ui()
  assert(game.player_hud.visible and not game.rival_hud.visible)
  var walk_speed:float=235.0 if game._is_mounted() else game.SPEED
  assert(game.route_supplies.size() >= 2)
  for flask in game.route_supplies:
   game.hero=flask
   game.grounded=true
   game.hp=4
   game._pickups()
   assert(game.drink_time>0)
   game._advance_drink(1.0)
   assert(game.hp==5,"Drinking heals once")
   game._pickups()
   assert(game.drink_time==0)
  game.free()
 print("Continuous running and grounded drinking passed in all five chapters")
 quit()
