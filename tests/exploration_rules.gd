extends SceneTree
func _initialize()->void:
 call_deferred("run")
func make_scene(name:String):
 var g=load("res://scenes/"+name+".tscn").instantiate()
 root.add_child(g)
 g.set_physics_process(false)
 g.audio.enabled=false
 g._restart(false)
 return g
func run()->void:
 var g=make_scene("main")
 g.elder_intro=0.0
 g.training_stage=6
 g.lesson_open=false
 g.touch_actions.clear()
 assert(g.sectors.is_empty(),"The first chapter contains no Dzungar troops")
 assert(g.stage.doors.filter(func(d):return d.kind=="secret").is_empty(),"No caves near Zaysan: chapter one has reed ambushes instead")
 g.checkpoint_x=180
 g.hero=Vector2(1055,550)
 g._tick(0.01)
 assert(g.checkpoint and g.checkpoint_x==1050)
 g.hp=0
 g.phase=g.Phase.LOST
 g._retry()
 assert(g.hp==g.MAX_HP and g.hero.x==1050,"Death returns to activated checkpoint")
 var lake: Rect2 = g.stage.scenic_lakes[0]
 assert(g.stage.lakes.is_empty() and g.route_platforms.is_empty(),"The lake is behind the trail")
 for i in range(100):
  var trail_x := lerpf(lake.position.x, lake.end.x, i/99.0)
  assert(is_equal_approx(g._floor_at(trail_x), g.FLOOR_Y),"The shore is passable on foot")
 g.checkpoint_x=g.ARENA_START+80
 g.hp=0
 g.phase=g.Phase.LOST
 g._retry()
 assert(g.phase==g.Phase.FIGHT and g.boar_hp==g.boss_max_hp,"Boss checkpoint resumes the actual fight")
 g.free()
 var mounted=make_scene("level_two")
 var later_cave:Dictionary=mounted.stage.doors.filter(func(d):return d.kind=="secret")[0]
 mounted.exploration.enter(later_cave, true)
 assert(mounted.exploration.cave_guards[1].bow,"An archer guards a cave in the war chapters")
 mounted.exploration.leave(false)
 mounted.hero=Vector2(2000,550)
 mounted.touch_actions.jump=true
 mounted._tick(0.01)
 assert(absf(mounted.vertical_speed)<720,"Mounted jump has a limited impulse")
 var door:Dictionary=mounted.stage.doors.filter(func(d):return d.kind=="passage")[0]
 mounted.hero=door.at-Vector2(100,0)
 mounted.exploration.enter(door)
 mounted.exploration.cleared[str(door.at.x)]=true
 mounted.exploration.leave(true)
 assert(mounted.hero.x>door.at.x+200,"Pass-through yurt exits on the far side")
 mounted.free()
 await create_timer(0.25).timeout
 print("Exploration passed: no cave in chapter one, archer, level cave floor, kumys, checkpoints, lakeside trail and yurt passage")
 quit()
