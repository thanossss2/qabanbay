extends SceneTree
var failed:=0
func verify(ok:bool,label:String)->void:
 if not ok:
  failed+=1
  push_error(label)
func _initialize()->void:call_deferred("run")
func fresh(name:String):
 var g=load("res://scenes/"+name+".tscn").instantiate()
 root.add_child(g)
 g.set_physics_process(false)
 g._restart(false)
 g.audio.enabled=false
 return g
func run()->void:
 var g=fresh("main")
 verify(g.chapter_screen.chapter_label.text=="I СЫНАҚ","Kazakh trial title")
 var at:Vector2=g.hero
 g.touch_actions.right=true
 g._tick(0.2)
 verify(g.hero==at and g.elder_started_at>=0,"Elder appears before any input moves the player")
 g.elder_intro=0
 g._tick(0.02)
 g._refresh_ui()
 verify(not g.lesson_arrow.visible and not g.lesson_hint.visible,"No pointer above joystick")
 g.hero.x=471
 g._tick(0.02)
 at=g.hero
 g._tick(0.4)
 verify(g.lesson_open and g.hero==at and g.panel.visible,"Jump lesson stops play")
 g._advance()
 g.tutorial.jump=true
 g.hero.x=1195
 g._tick(0.02)
 verify(g.lesson_open and g.heading.text=="Найза сериясы","Training pauses before dummy")
 g._advance()
 g.training_stage=6
 g._toggle_pause()
 verify(g.primary.text=="Жалғастыру" and g.secondary.text=="Шығу" and not g.body.text.contains("K"),"Pause menu")
 g._toggle_pause()
 g._refresh_ui()
 var mid:Vector2=g.stick.get_global_rect().get_center()
 var stick_touch:=InputEventScreenTouch.new()
 stick_touch.index=0
 stick_touch.pressed=true
 stick_touch.position=mid+Vector2(45,0)
 g._input(stick_touch)
 var act:=InputEventScreenTouch.new()
 act.index=1
 act.pressed=true
 act.position=g.action_buttons.attack.get_global_rect().get_center()
 g._input(act)
 verify(g._held("right") and g._held("attack") and g.get_viewport_rect().has_point(mid),"Two touches, one stick and one attack")
 g._clear_input()
 g.grounded=false
 g.vertical_speed=-120
 g._attack(false)
 g._attack(true)
 verify(g.attack_timer==0 and g.super_delay==0,"No attack in the air")
 g.hero=g.route_supplies[0]
 g.grounded=true
 g.vertical_speed=0
 g.hp=3
 g._pickups()
 at=g.hero
 g.touch_actions.right=true
 g._tick(.4)
 verify(g.drink_time>0 and g.hero==at and g.hp==3,"Drink stops movement and healing waits")
 g._tick(.5)
 verify(g.hp==4,"Drink heals on completion")
 g._restart(false)
 g.hero=Vector2(g.ARENA_START-420,g.FLOOR_Y)
 g.phase=g.Phase.CINEMATIC
 g.horse_event=0
 verify(g._herd_start()-g.boar.x>400,"Herd and boar start separated")
 for i in range(400):
  g._tick_cinematic(1.0/60)
  if g.horse_fled:break
 verify(absf(g._herd_start()-g.boar.x-g.HERD_CONTACT)<1 and g.horse_fled,"Herd flees on physical contact")
 for direction in [-1.0,1.0]:
  g._restart(false)
  g.phase=g.Phase.FIGHT
  g.boar_hp=1
  g.hero=g.boar-Vector2(100*direction,0)
  g.facing=direction
  g.boar_facing=-direction
  g._attack()
  g.attack_timer=g.attack_length*0.55
  g._resolve_attack()
  verify(g.phase==g.Phase.CINEMATIC and g.boar_hp==0,"Last hit starts the finishing sequence")
  for frame in range(55):g._tick_cinematic(1.0/60)
  verify(absf(g.hero.x+direction*133.0-(g.boar.x+g.boar_facing*8.0))<1,"The spear meets the boar from either side")
  verify(g.defeated_enemies.size()==1 and g.phase==g.Phase.CINEMATIC,"Victory plays before the chapter ends")
 g.free()
 g=fresh("level_two")
 for frame in range(90):
  g._tick(1.0/60)
 var door:Dictionary=g.stage.doors.filter(func(d):return d.kind=="passage")[0]
 verify(absf(door.at.x-g.WORLD_END*0.5)<2,"Mid-route yurt")
 g.sector_index=g.sectors.size()
 g.hero=door.at-Vector2(20,0)
 g.touch_actions.right=true
 for i in range(3):g._tick(1.0/60)
 verify(g.exploration.inside and g.exploration.room_x<400,"Walk into the yurt from the left")
 for i in range(480):g._tick(1.0/60)
 verify(not g.exploration.inside and g.hero.x>door.at.x and g.exploration.drunk,"Walk through the yurt, drink and exit while holding one direction")
 g.hero=door.at+Vector2(20,0)
 g.touch_actions={"left":true}
 for i in range(3):g._tick(1.0/60)
 verify(g.exploration.inside and g.exploration.room_x>900,"Enter from the right threshold")
 for i in range(430):g._tick(1.0/60)
 verify(not g.exploration.inside and g.hero.x<door.at.x,"Walk back through the left exit")
 g.free()
 g=fresh("level_three")
 g.duel="bows"
 g.hero=Vector2(800,550)
 g.boar=Vector2(1210,550)
 g._arrow(Vector2(855,438),-1.0,false)
 for i in range(12):g._fly_arrows(1.0/60)
 verify(g.hp==g.MAX_HP-1,"An enemy arrow damages the player")
 var boss_hp:int=g.boar_hp
 g._arrow(Vector2(1150,438),1.0,true)
 for i in range(12):g._fly_arrows(1.0/60)
 verify(g.boar_hp==boss_hp-1,"A player arrow damages Arslan")
 g.free()
 await create_timer(0.25).timeout
 print("Field controls and encounters: ",failed," failures")
 quit(failed)

