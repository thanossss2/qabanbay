extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
 var g=load("res://scenes/level_two.tscn").instantiate()
 root.add_child(g)
 g.set_physics_process(false)
 g._restart(false)
 g.training_stage=6
 g.audio.enabled=false
 assert(g.route_depths.all(func(r):return r.depth<=0 or r.span.y-r.span.x>=400),"No small pits remain")
 assert(not g.stage.decor.any(func(d):return d.name=="tumbleweed"))
 g.hero=Vector2(2600,550)
 g._deploy(g.sectors[0])
 var enemy:Dictionary=g.guards[0]
 enemy.x=2600.0
 enemy.floor=550.0
 g.hero=Vector2(2600,440)
 g.grounded=false
 g._attack()
 g.super_charge_hits=g.SUPER_REQUIRED_HITS
 g._attack(true)
 assert(not g.air_kick and g.attack_timer==0 and g.super_delay==0,"Both attacks require firm ground")
 g.hero=Vector2(2570,550)
 g.grounded=true
 g.vertical_speed=0
 g.facing=1
 g._attack()
 var hp:int=enemy.hp
 g.attack_timer=0.15
 g._resolve_attack()
 g._resolve_attack()
 assert(enemy.hp==hp-1,"A spear strike registers once")
 g.attack_timer=0
 g.super_charge_hits=g.SUPER_REQUIRED_HITS
 g._attack(true)
 g.attack_timer=0.1
 g._resolve_attack()
 assert(enemy.hp==0 and g.super_charge_hits==0,"A fresh super defeats a regular rider")
 g.free()
 print("Airborne attacks blocked, ground hit registers once, super defeats a rider")
 quit()
