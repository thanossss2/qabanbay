extends SceneTree
## Chapter I melee: three-swing combo with hitstop, reed ambushes that lock the
## trail until every boar is down, and a boss that is dazed by ramming a tree.
const DT := 1.0 / 60.0
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  push_error(message)

func _initialize() -> void:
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
 return g

func frames(g, count: int) -> void:
 for i in range(count):
  g._physics_process(DT)

func press(g) -> void:
 g._queue_attack("attack")

func run() -> void:
 var g = spawn()
 # Level shape: shorter trail, no caves in chapter I, five reed ambushes.
 check(is_equal_approx(g.WORLD_END, 13650.0), "Chapter I trail is 20% shorter")
 check(g.stage.doors.filter(func(d): return d.kind == "secret").is_empty(), "Chapter I has no cave entrances")
 check(g.reeds.ambushes.size() == 5, "Five reed ambushes line the trail")
 check(g.sectors.is_empty(), "Chapter I has no soldier sectors")
 var last_zone: Vector2 = g.reeds.ambushes.back().zone
 check(last_zone.y < g.ARENA_START - 420.0, "The last ambush ends before the herd cutscene trigger")

 # Combo on the straw dummy: two jabs wear it down, the finisher breaks it.
 g.training_stage = 3
 g.hero = Vector2(1330, g.FLOOR_Y)
 g.facing = 1.0
 g.dummy_hp = 3
 var max_stop := 0.0
 var seen_steps := {}
 for i in range(90):
  if i in [0, 14, 28]:
   press(g)
  g._physics_process(DT)
  max_stop = maxf(max_stop, g.hitstop)
  if g.combo_step > 0:
   seen_steps[g.combo_step] = true
 check(seen_steps.has(1) and seen_steps.has(2) and seen_steps.has(3), "Three presses chain jab, jab, finisher")
 check(g.dummy_hp == 0, "Only the complete combo breaks the dummy (hp %d)" % g.dummy_hp)
 check(max_stop >= 0.12, "The finisher freezes the scene longer (hitstop %.3f)" % max_stop)
 g.lesson_open = false
 g.panel.hide()
 g.training_stage = 6
 frames(g, 40)
 check(g.combo_step == 0, "The combo resets after its window closes")

 # Holding the button must not auto-chain swings.
 g.training_stage = 6
 g.hero = Vector2(2600, g.FLOOR_Y)
 g.keys[KEY_J] = true
 var swings := 0
 var was := false
 for i in range(60):
  g._physics_process(DT)
  if g.attack_timer > 0.0 and not was:
   swings += 1
  was = g.attack_timer > 0.0
 g.keys.clear()
 check(swings <= 1, "Holding attack does not repeat swings (%d)" % swings)

 # Reed ambush: entering the clearing locks the camera and the trail.
 var first: Dictionary = g.reeds.ambushes[0]
 g.hero = Vector2(first.zone.x + 260.0, g.FLOOR_Y)
 g.grounded = true
 frames(g, 2)
 check(g.reeds.active() and g.arena_lock.y > g.arena_lock.x, "Ambush locks the clearing")
 g.hero.x = first.zone.y + 400.0
 frames(g, 1)
 check(g.hero.x <= first.zone.y, "The hero cannot leave an open ambush")
 # Fight it out: keep facing the nearest boar and keep swinging.
 var stunned := false
 var launched := false
 for i in range(60 * 40):
  g.invulnerable = 5.0
  g.hp = g.MAX_HP
  var target = null
  for b in g.reeds.boars:
   if b.hp > 0 and b.state != "enter" and (target == null or absf(b.x - g.hero.x) < absf(target.x - g.hero.x)):
    target = b
  if target != null:
   g.keys[KEY_D] = target.x > g.hero.x + 90.0
   g.keys[KEY_A] = target.x < g.hero.x - 90.0
   if absf(target.x - g.hero.x) < 140.0 and g.attack_timer <= 0.0:
    g.facing = signf(target.x - g.hero.x) if target.x != g.hero.x else 1.0
    press(g)
  for b in g.reeds.boars:
   stunned = stunned or b.state == "stun"
   launched = launched or b.state == "air"
  g._physics_process(DT)
  if first.state == "done":
   break
 g.keys.clear()
 check(stunned, "Jabs put boars into hitstun")
 check(launched, "The finisher launches boars")
 check(first.state == "done", "The first ambush can be cleared (state %s)" % first.state)
 frames(g, 2)
 check(g.arena_lock == Vector2.ZERO, "Clearing the ambush reopens the trail")

 # A charging boar that is jumped over does not hurt the hero.
 g.reeds.boars.clear()
 var second: Dictionary = g.reeds.ambushes[1]
 g.hero = Vector2(second.zone.x + 260.0, g.FLOOR_Y)
 frames(g, 2)
 g.reeds.boars.clear()
 second.sent = second.wave.size()
 g.reeds.boars.append({"kind":"boar", "x":g.hero.x + 260.0, "y":g.FLOOR_Y, "vx":0.0, "vy":0.0, "hp":4, "max":4, "state":"charge", "timer":0.6, "facing":-1.0, "dir":-1.0, "stride":0.0, "hit":0.0, "shiver":0.0, "down":0.0, "cool":0.0, "id":7, "age":0.0})
 g.invulnerable = 0.0
 g.hp = g.MAX_HP
 g.vertical_speed = -g.FOOT_JUMP
 g.grounded = false
 g.hero.y = g.FLOOR_Y - 1.0
 for i in range(24):
  g._physics_process(DT)
 check(g.hp == g.MAX_HP, "Jumping over a charge avoids the tusks")
 for i in range(60):
  if g.grounded: break
  g._physics_process(DT)
 # Standing in the way does hurt and knocks the hero back.
 g.reeds.boars[0].state = "charge"
 g.reeds.boars[0].timer = 0.6
 g.reeds.boars[0].dir = -1.0
 g.reeds.boars[0].x = g.hero.x + 150.0
 g.invulnerable = 0.0
 g.hp = g.MAX_HP
 var before_x: float = g.hero.x
 for i in range(40):
  g._physics_process(DT)
  if OS.get_environment("COMBAT_DEBUG") != "":
   print("kb ", i, " hero=", g.hero, " push=", g.hurt_push, " boar=", g.reeds.boars[0].x, " st=", g.reeds.boars[0].state, " lock=", g.arena_lock, " stop=", g.hitstop)
  if OS.get_environment("COMBAT_DEBUG") != "":
   var d = g.reeds.boars[0]
   print("charge ", i, " hero=", int(g.hero.x), ",", int(g.hero.y), " boar=", int(d.x), " st=", d.state, " inv=", g.invulnerable, " hp=", g.hp, " lock=", g.arena_lock, " active=", g.reeds.active(), " phase=", g.phase, " lesson=", g.lesson_open, " drink=", g.drink_time)
 check(g.hp == g.MAX_HP - 1, "A charge that connects costs a heart")
 check(g.hero.x < before_x - 30.0, "Getting hit knocks the hero back")

 # Boss: a dodged charge ends against the clearing's trees and dazes the boar.
 var b = spawn()
 b.phase = b.Phase.FIGHT
 b.countdown = 0.0
 b.hero = Vector2(b.ARENA_START + 1500.0, b.FLOOR_Y)
 b.boar = Vector2(b.ARENA_START + 600.0, b.FLOOR_Y)
 b.boar_state = "charge"
 b.charge_direction = -1.0
 b.boar_facing = -1.0
 b.boar_timer = 3.0
 for i in range(120):
  b._physics_process(DT)
  if b.boar_state == "stunned":
   break
 check(b.boar_state == "stunned", "Ramming the tree dazes the boss (%s)" % b.boar_state)
 # A full combo on the dazed boss deals four damage.
 b.hero = Vector2(b.boar.x + 120.0, b.FLOOR_Y)
 b.facing = -1.0
 var hp_before: int = b.boar_hp
 for i in range(80):
  if i % 9 == 0 and i < 54:
   b._queue_attack("attack")
  b._physics_process(DT)
  if OS.get_environment("COMBAT_DEBUG") != "":
   print(i, " step=", b.combo_step, " t=", snappedf(b.attack_timer,0.01), " stop=", snappedf(b.hitstop,0.01), " hp=", b.boar_hp, " hero=", int(b.hero.x), " boar=", int(b.boar.x), " st=", b.boar_state, " buf=", snappedf(b.attack_buffer,0.01), " g=", b.grounded)
 check(hp_before - b.boar_hp >= 4, "Mashing a combo on the dazed boss lands at least 1+1+2 (%d)" % (hp_before - b.boar_hp))

 # Higher jump for young Erasyl.
 var j = spawn()
 j.hero = Vector2(2600, j.FLOOR_Y)
 j.grounded = true
 j.touch_actions.jump = true
 var apex := 0.0
 for i in range(60):
  j._physics_process(DT)
  j.touch_actions.jump = false
  apex = maxf(apex, j.FLOOR_Y - j.hero.y)
 check(apex >= 115.0, "Jump clears about 125 px (%.0f)" % apex)

 # Bodies are solid: walking into a boar stops at its flank.
 var first2: Dictionary = j.reeds.ambushes[0]
 j.hero = Vector2(first2.zone.x + 300.0, j.FLOOR_Y)
 j._physics_process(DT)
 j.reeds.boars.clear()
 first2.sent = first2.wave.size()
 j.reeds.boars.append({"kind":"boar", "x":j.hero.x + 160.0, "y":j.FLOOR_Y, "vx":0.0, "vy":0.0, "hp":4, "max":4, "state":"recover", "timer":5.0, "facing":-1.0, "dir":-1.0, "stride":0.0, "hit":0.0, "shiver":0.0, "down":0.0, "cool":9.0, "id":11, "age":0.0})
 j.keys[KEY_D] = true
 for i in range(90):
  j.invulnerable = 5.0
  j._physics_process(DT)
 j.keys.clear()
 check(j.hero.x < j.reeds.boars[0].x - 40.0, "The hero cannot walk through a boar (%d vs %d)" % [j.hero.x, j.reeds.boars[0].x])
 # A charge meeting a grounded hero stops on him instead of passing through.
 var boar_d: Dictionary = j.reeds.boars[0]
 boar_d.x = j.hero.x + 220.0
 boar_d.state = "charge"
 boar_d.dir = -1.0
 boar_d.timer = 0.8
 j.invulnerable = 0.0
 for i in range(40):
  j._physics_process(DT)
 check(boar_d.x > j.hero.x, "A charging boar never passes a grounded hero")
 j.queue_free()

 # Boss camera keeps both fighters on screen, even across the clearing.
 var c = spawn()
 c.phase = c.Phase.FIGHT
 c.countdown = 0.0
 c.horse_fled = true
 c.hero = Vector2(c.ARENA_START + 120.0, c.FLOOR_Y)
 c.boar = Vector2(c.ARENA_START + 500.0, c.FLOOR_Y)
 c.boar_state = "charge"
 c.charge_direction = 1.0
 c.boar_facing = 1.0
 c.boar_timer = 3.0
 c.camera_x = c.hero.x - 430.0
 var worst := 0.0
 for i in range(240):
  c.invulnerable = 5.0
  c._physics_process(DT)
  if i > 50:
   var half: float = 640.0 / c.lens
   var mid: float = c.camera_x + 640.0
   worst = maxf(worst, maxf(absf(c.boar.x - mid) + 90.0 - half, absf(c.hero.x - mid) + 20.0 - half))
 check(worst <= 40.0, "Boss and hero stay framed during a cross-arena charge (overflow %.0f)" % worst)
 check(c.lens < 1.0, "The camera zooms out when the boss runs far away (%.2f)" % c.lens)

 # Creeks replace the ravines: jumpable with a run-up, a dunk costs a heart.
 var w = spawn()
 check(w.stage.streams.size() == 2 and w.stage.ravines.filter(func(r): return r.depth > 0).is_empty(), "Chapter I has creeks instead of pits")
 var creek: Vector2 = w.stage.streams[0]
 w.hero = Vector2(creek.x - 40.0, w.FLOOR_Y)
 w.grounded = true
 w.keys[KEY_D] = true
 w.keys[KEY_K] = true
 w.touch_actions.jump = true
 for i in range(90):
  w._physics_process(DT)
  w.touch_actions.jump = false
 w.keys.clear()
 check(w.hero.x > creek.y and w.hp == w.MAX_HP, "A running jump clears the creek")
 w.hero = Vector2(creek.x - 10.0, w.FLOOR_Y)
 w.bank_point = w.hero
 w.keys[KEY_D] = true
 for i in range(120):
  w._physics_process(DT)
  if w.hp < w.MAX_HP:
   break
 w.keys.clear()
 check(w.hp == w.MAX_HP - 1 and w.hero.x < creek.x and w.phase == w.Phase.EXPLORE, "Walking into the creek costs a heart and returns to the bank")

 print("combat_feel_rules: %d checks, %d failures" % [checks, failures])
 quit(1 if failures > 0 else 0)
