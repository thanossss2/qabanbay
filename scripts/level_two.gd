extends "res://scripts/game.gd"

# Each marker owns one battle sector with a limited active wave.
var guards: Array[Dictionary] = []
var sectors: Array[Dictionary] = []
var sector_index := 0
var arrows: Array[Dictionary] = []
var spikes: Array = []
var kills := 0
var duel := "approach"
var duel_mode := "approach"
var duel_cooldown := 0.0
var duel_previous_dx := 0.0
var jump_counted := false
var passes := 0
var shots_fired := 0
var arslan_dir := -1.0
var duel_shot := false
var arslan_bow_facing:=1.0
var challenge_ride := false
var duel_attack_timer := 0.0
var cover_time := 0.0
var retreat := false
var horse_waiting := false
var horse_x := 0.0
var objective_strip: Label
var reeds = preload("res://scripts/reed_ambush.gd").new()
func _ready() -> void:
 reeds.setup(self)
 super._ready()
 if chapter_number>1:
  CharacterFrames.Cast.sheet("archer")
  CharacterFrames.Cast.sheet("infantry")
 objective_strip = _label(17,Color("ffdf9c"))
 objective_strip.position = Vector2(30,20)
 objective_strip.size = Vector2(850,52)
 ui.add_child(objective_strip)

func _advance() -> void:
 if chapter_number==1:
  super._advance()
  return
 if paused:
  _toggle_pause()
 elif phase == Phase.ENCOUNTER:
  phase = Phase.EXPLORE
  panel.hide()
  _clear_input()
 elif phase == Phase.TITLE:
  _restart(false)
  phase = Phase.INTRO
  dialog_index = 0
  _show_dialog(stage.intro)
 elif phase in [Phase.INTRO,Phase.OUTRO]:
  var lines: Array = stage.intro if phase == Phase.INTRO else stage.outro
  dialog_index += 1
  if dialog_index < lines.size():
   _show_dialog(lines)
  elif phase == Phase.INTRO:
   phase = Phase.EXPLORE
   panel.hide()
   _clear_input()
  else:
   phase = Phase.WON
   _show_results()
 else:
  super._advance()
 _refresh_ui()

func _restart(at_checkpoint: bool) -> void:
 death_at=-1.0
 if at_checkpoint:
  var resume_room:Dictionary=exploration.room.duplicate() if exploration.inside else {}
  drink_time=0.0
  elder_intro=0.0
  super_delay=0.0
  _reset_stride()
  countdown=0.0
  hp=MAX_HP
  exploration.inside=false
  exploration.bounce=0
  hero=Vector2(checkpoint_x,checkpoint_y)
  grounded=true
  stride_moving=false
  attack_buffer=0
  if chapter_number==3 and duel in ["bows","spears"]:
   hero=Vector2(ARENA_START+90,FLOOR_Y)
   boar=hero+Vector2(480,0)
   arslan_dir=-1.0
   duel_previous_dx=boar.x-hero.x
   duel_mode="approach"
   duel_cooldown=1.0
   arrows.clear()
   _begin_faceoff()
  phase=Phase.EXPLORE
  hurt_push=0.0
  combo_step=0
  combo_window=0.0
  hitstop=0.0
  arena_lock=Vector2.ZERO
  if chapter_number==1:
   reeds.restart_open()
  if chapter_number==1 and checkpoint_x>=ARENA_START:
   phase=Phase.FIGHT
   boar=stage.boss_spawn
   boar_hp=boss_max_hp
   boar_state="approach"
   boar_timer=0
   horse_fled=true
   horse_event=5
   herd_contact_at=-1.0
   _begin_faceoff()
  vertical_speed=0
  camera_x=clampf(hero.x-430.0,0.0,WORLD_END-1280.0)
  invulnerable=2
  attack_timer=0
  super_timer=0
  air_kick=false
  panel.hide()
  paused=false
  _clear_input()
  if not resume_room.is_empty():
   exploration.enter(resume_room)
  return
 super._restart(false)
 dummy_hp=3 if chapter_number==1 else 0
 kills=0
 retreat=false
 horse_waiting=false
 cover_time=0
 challenge_ride=false
 duel="approach"
 duel_mode="approach"
 duel_cooldown=0
 passes=0
 shots_fired=0
 arslan_dir=-1
 duel_shot=false
 duel_attack_timer=0
 guards.clear()
 sectors.clear()
 sector_index = 0
 arrows.clear()
 spikes=stage.spikes.duplicate()
 var specs:Array=stage.get("guard_specs",[]).duplicate()
 specs.sort_custom(func(a, b): return a.at < b.at)
 hurt_push=0.0
 combo_step=0
 combo_window=0.0
 hitstop=0.0
 arena_lock=Vector2.ZERO
 if chapter_number==1:
  # Chapter I has no soldiers: its markers are reed ambushes of wild boars.
  reeds.reset(specs)
  specs=[]
 for i in range(specs.size()):
  var spec:Dictionary=specs[i]
  var z:=_zone(spec.at)
  sectors.append({"zone":z,"home":spec.at,"floor":_floor_at(spec.at),"left":spec.count,"sent":0,"id":i,"camp":spec.camp,"archer_first":spec.get("archer_first",false),"triggered":false,"deploy_after":0.0})

func _is_mounted() -> bool:
 return chapter_number in [2,3]

func _zone(x:float) -> Vector2:
 var zone:=Vector2(maxf(80,x-650),minf(WORLD_END-600,x+720))
 for r in route_depths:
  if x>r.span.x and x<r.span.y and r.depth>0:
   return Vector2(r.span.x+100,r.span.y-125)
 for obstacle in route_gaps+spikes:
  if obstacle.y<x:
   zone.x=maxf(zone.x,obstacle.y+150)
  elif obstacle.x>x:
   zone.y=minf(zone.y,obstacle.x-150)
 return zone

func _active(id: int) -> Array:
 return guards.filter(func(g): return g.hp>0 and g.id==id)

func _deploy(sector:Dictionary) -> void:
 if hero.x<sector.zone.x-650 or sector.left<=0 or elapsed<sector.deploy_after:
  return
 if not _active(sector.id).is_empty():
  return
 sector.triggered=true
 var rank:int=sector.sent
 var screen_right:=maxf(camera_x+get_viewport_rect().size.x,hero.x+850)
 var spawn_x:=maxf(sector.zone.x+220,screen_right+185)
 var bow: bool = chapter_number != 1 and rank % 2 == (0 if sector.archer_first else 1)
 var g:Dictionary={"id":sector.id,"zone":sector.zone,"x":spawn_x,"floor":_floor_at(spawn_x),"hp":int(stage.guard_hp),"bow":bow,"state":"arrive","timer":0.10,"facing":-1.0,"moving":false,"down":0.0,"hit":0.0,"age":0.0,"mounted":_is_mounted()}
 guards.append(g)
 sector.left-=1
 sector.sent+=1
 sector.deploy_after=elapsed+0.24
 if rank>0 and sector.camp:
  audio.play("enemy")

func _boss_present() -> bool:
 return super._boss_present() or (chapter_number==3 and phase==Phase.EXPLORE and duel in ["bows","spears"] and boar_hp>0)

func _tick(delta: float) -> void:
 if chapter_number==1 and phase==Phase.FIGHT and horse_fled and not paused: horse_event+=delta
 if not paused and _counting_in(delta):
  if challenge_ride:
   boar.x=move_toward(boar.x,hero.x+510,delta*550)
   duel_previous_dx=boar.x-hero.x
   challenge_ride=boar.x>hero.x+510
  return
 if chapter_number==1 and phase==Phase.FIGHT:
  arena_lock=Vector2.ZERO
  super._tick(delta)
  return
 if paused or phase != Phase.EXPLORE:
  return
 var was_inside:bool=exploration.inside
 super._tick(delta)
 if was_inside:return
 if lesson_open or drink_time>0.0 or elder_intro>0.0: return
 if is_instance_valid(exploration) and (exploration.inside or exploration.bounce>0 or exploration.collapsing or exploration.remount_left>0):return
 if phase != Phase.EXPLORE:
  return
 if chapter_number == 1:
  reeds.step(delta)
  arena_lock=reeds.lock()
 elif chapter_number == 3 and duel in ["bows","spears"]:
  _duel_step(delta)
 else:
  _battle_step(delta)
 if phase == Phase.EXPLORE:
  _fly_arrows(delta)

func _battle_step(delta:float) -> void:
 while sector_index < sectors.size():
  var sector := sectors[sector_index]
  _deploy(sector)
  if sector.left>0 or not _active(sector.id).is_empty():
   hero.x=minf(hero.x,sector.zone.y+30)
   break
  # After a cleared encounter, retry from the last grounded spot reached.
  if exploration.safe.x>checkpoint_x:
   checkpoint=true
   checkpoint_x=exploration.safe.x
   checkpoint_y=exploration.safe.y
  sector_index += 1
 for g in guards:
  var previous_x: float = g.x
  var previous_step:float=g.get("stride",0.0)
  _guard_step(g,delta)
  g.stride = fposmod(float(g.get("stride", 0.0)) + absf(g.x-previous_x) * 6.0 / (125.0 if g.mounted else 90.0), 6.0)
  if g.mounted and g.moving and g.hp>0 and g.stride<previous_step and absf(g.x-hero.x)<790:_hoof_dust(Vector2(g.x,g.floor),g.facing)
  if phase!=Phase.EXPLORE:
   return
 if sector_index < sectors.size():
  var sector := sectors[sector_index]
  var pair:=_active(sector.id).filter(func(g):return g.state!="arrive")
  if pair.size()>=2:
   pair.sort_custom(func(a,b):return a.x<b.x)
   var spacing:=minf(145,(sector.zone.y-sector.zone.x)/maxi(1,pair.size()-1))
   for i in range(1,pair.size()):
    pair[i].x=maxf(pair[i].x,pair[i-1].x+spacing)
   var shift:=maxf(0,pair.back().x-sector.zone.y)
   for member in pair:
    member.x-=shift
    member.floor=_floor_at(member.x)
 var all_clear := sector_index >= sectors.size()
 if chapter_number==3 and duel=="approach" and all_clear and hero.x>=ARENA_START+60:
  duel="bows"
  challenge_ride=true
  boar=Vector2(maxf(hero.x+1060,camera_x+get_viewport_rect().size.x+130),FLOOR_Y)
  _begin_faceoff()
  boar_hp=boss_max_hp
  duel_previous_dx=boar.x-hero.x
  _notice("Три попадания или три прыжка через всадника")
 elif chapter_number>1 and all_clear and hero.x>=float(stage.exit_x) and (chapter_number!=3 or duel=="rally"):
  _win()

func _space_pair(a: Dictionary,b: Dictionary,z: Vector2) -> void:
 var left: Dictionary = a if a.x<=b.x else b
 var right: Dictionary = b if left==a else a
 var space := minf(145.0,z.y-z.x)
 if right.x-left.x<space:
  left.x=clampf((left.x+right.x-space)*0.5,z.x,z.y-space)
  right.x=left.x+space

func _guard_step(g: Dictionary,dt: float) -> void:
 g.age+=dt
 g.hit=maxf(0,g.hit-dt)
 if g.hp<=0:
  g.down+=dt
  return
 g.floor=_floor_at(g.x)
 if g.state=="arrive":
  var destination:float=clampf(hero.x+250,g.zone.x,g.zone.y)
  var old_x:float=g.x
  g.x=move_toward(g.x,destination,dt*(535 if g.mounted else 395))
  g.floor=_floor_at(g.x)
  g.moving=absf(g.x-old_x)>0.05
  if g.moving:g.facing=signf(g.x-old_x)
  if g.x>=g.zone.x and g.x<=g.zone.y and (not sectors[g.id].camp or g.age>0.55):
   g.state="patrol"
  return
 var z: Vector2=g.zone
 var dx: float=hero.x-g.x
 var engage: bool = hero.x>=z.x-800 and hero.x<=z.y+180
 g.moving=false
 g.timer-=dt
 match g.state:
  "patrol":
   if not engage:
    return
   g.facing=1.0 if dx>=0 else -1.0
   var reach := 270.0 if g.bow else 116.0
   var dest := clampf(hero.x-g.facing*reach,z.x-650,z.y+150)
   var old: float=g.x
   if absf(dx)>reach+12:
    g.x=move_toward(g.x,dest,dt*(385 if g.mounted else 300))
   g.moving=absf(g.x-old)>0.05
   if absf(dx)<(510 if g.bow else 160) and g.timer<=0:
    g.state="aim"
    g.timer=BOW_WINDUP if g.bow else MELEE_WINDUP
  "aim":
   if not g.bow and dx*g.facing>85:
    var advance:=minf(absf(dx)-85,dt*(250.0 if g.mounted else 185.0))
    g.x=clampf(g.x+g.facing*advance,z.x-650,z.y+150)
    g.moving=advance>0.05
    g.floor=_floor_at(g.x)
    dx=hero.x-g.x
   if g.timer<=0:
    g.state="strike"
    g.timer=0.24
    if g.bow:
     _arrow(Vector2(g.x,g.floor-(116 if g.mounted else 77)),g.facing,false)
    elif engage and dx*g.facing>=-12 and absf(dx)<161 and hero.y>g.floor-62 and invulnerable<=0:
     _hurt()
    if not g.bow:
     audio.play("spear")
  "strike":
   if g.timer<=0:
    g.state="patrol"
    g.timer=(1.00 if g.bow else 0.54)/REENGAGE_FACTOR

func _arrow(p: Vector2,dir: float,ally: bool) -> void:
 arrows.append({"p":p,"v":dir*(650.0 if ally else 520.0),"vy":-48.0,"ally":ally,"age":0.0})
 audio.play("bow")

func _fly_arrows(dt:float) -> void:
 for i in range(arrows.size()-1,-1,-1):
  var shot:Dictionary=arrows[i]
  var prev:Vector2=shot.p
  shot.vy=float(shot.get("vy",-48.0))+105.0*dt
  shot.p+=Vector2(shot.v,shot.vy)*dt
  shot.age+=dt
  var target:Vector2=boar if shot.ally else hero
  var height:=160.0 if _is_mounted() else 113.0
  var body_rect:=Rect2(target-Vector2(26,height),Vector2(52,height-5))
  var entry_x:=clampf(prev.x,body_rect.position.x,body_rect.end.x)
  var fraction:=clampf((entry_x-prev.x)/(shot.v*maxf(dt,0.00001)),0.0,1.0)
  var intercept:=prev.lerp(shot.p,fraction)
  if body_rect.grow(1.0).has_point(intercept) and (not shot.ally or duel=="bows"):
   arrows.remove_at(i)
   if shot.ally:
    boar_hp=maxi(1,boar_hp-1)
    hit_flash=0.16
    audio.play("hit")
   elif invulnerable<=0: _hurt()
   if phase==Phase.LOST:return
  elif shot.age>2.8 or shot.p.y>_floor_at(shot.p.x):
   arrows.remove_at(i)

func _attack(power:bool=false)->void:
 if not (exploration.room_grounded if exploration.inside else grounded and vertical_speed>=0):return
 if attack_timer>0 or drink_time>0 or (power and super_charge_hits<SUPER_REQUIRED_HITS):return
 if chapter_number==3 and duel=="bows" and not exploration.inside:
  if power and not _held("attack"):return
  super._attack(false)
 else:
  super._attack(power)

func _duel_step(dt:float) -> void:
 var arena_end:=ARENA_START+1800
 hero.x=clampf(hero.x,ARENA_START+40,arena_end-60)
 var previous_attack:=duel_attack_timer
 duel_attack_timer=maxf(0,duel_attack_timer-dt)
 duel_cooldown-=dt
 var dx:float=hero.x-boar.x
 if duel=="bows":
  if previous_attack>0.15 and duel_attack_timer<=0.15:
   _arrow(boar+Vector2(46*arslan_bow_facing,-112),arslan_bow_facing,false)
  boar.x+=arslan_dir*285*dt
  if absf(dx)<590 and absf(dx)>210 and not duel_shot and dx*arslan_dir>0:
   duel_shot=true
   duel_attack_timer=0.30
   arslan_bow_facing=arslan_dir
  var new_dx:=boar.x-hero.x
  if grounded:
   jump_counted=false
  if new_dx*duel_previous_dx<=0 and absf(new_dx)<80:
   if hero.y<FLOOR_Y-74 and not jump_counted:
    passes+=1
    jump_counted=true
    audio.play("pickup")
   elif hero.y>FLOOR_Y-73 and invulnerable<=0:
    _hurt()
  duel_previous_dx=new_dx
  if boar.x<ARENA_START+90 or boar.x>arena_end-90:
   boar.x=clampf(boar.x,ARENA_START+90,arena_end-90)
   arslan_dir=-arslan_dir
   duel_shot=false
  if passes>=3 or boar_hp<=boss_max_hp-3:
   duel="spears"
   arrows.clear()
   duel_mode="approach"
   duel_cooldown=0.8
   _notice("Арслан берётся за копьё!")
 else:
  match duel_mode:
   "approach":
    arslan_dir=1 if dx>0 else -1
    boar.x=move_toward(boar.x,hero.x,dt*295)
    if absf(dx)<300 and duel_cooldown<=0:
     duel_mode="windup"
     duel_cooldown=0.70
   "windup":
    if duel_cooldown<=0:
     duel_mode="thrust"
     duel_cooldown=0.70
     duel_attack_timer=0.30
     audio.play("spear")
   "thrust":
    boar.x=clampf(boar.x+arslan_dir*370*dt,ARENA_START+60,arena_end-60)
    if absf(boar.x-hero.x)<125 and hero.y>FLOOR_Y-74 and invulnerable<=0:
     _hurt()
    if duel_cooldown<=0:
     duel_mode="recover"
     duel_cooldown=0.38
   "recover":
    if duel_cooldown<=0:
     duel_mode="approach"
 boar_facing=arslan_dir

func _resolve_attack() -> void:
 if chapter_number==1:
  super._resolve_attack()
 if attack_timer<=0 or phase!=Phase.EXPLORE:
  return
 if chapter_number==3 and duel=="bows" and not exploration.inside:
  if grounded and attack_timer<=0.15 and not swing_hits.has("bow"):
   swing_hits.bow=true
   shots_fired+=1
   _arrow(hero+Vector2(48*facing,-113),facing,true)
  return
 if chapter_number==3 and duel=="spears" and _can_hit(Rect2(boar.x-40,FLOOR_Y-175,80,175),"arslan"):
  swing_hits.arslan=true
  boar_hp=maxi(0,boar_hp-(mini(_strike_damage(),maxi(0,boar_hp-1)) if empowered else 1))
  if not empowered:
   _register_normal_hit()
  hit_flash=0.16
  audio.play("hit")
  if boar_hp==0:
   defeated_enemies["arslan"] = true
   duel="rally"
   defeated_at=clock
   arrows.clear()
   _notice("Арслан повержен. Путь к отряду открыт.")
 if chapter_number==1:
  _strike_reeds()
  return
 for i in range(guards.size()):
  var g: Dictionary=guards[i]
  var key := "soldier_%d"%i
  if g.hp>0 and _can_hit(Rect2(g.x-35,g.floor-(170 if g.mounted else 125),70,170),key):
   swing_hits[key]=true
   g.hp=0 if empowered else maxi(0,g.hp-1)
   if not empowered:
    _register_normal_hit()
   g.hit=0.20
   # A well-timed hit can interrupt the windup. The defender can commit
   # their next attack even if the player continuously holds the button.
   if g.hp>0 and g.state=="aim" and g.age>=float(g.get("brace_until",0)):
    g.state="patrol"
    g.timer=.16
    g.brace_until=g.age+1.15
   _burst(Vector2(g.x,g.floor-75),Color("eac28a"),7)
   audio.play("hit")
   if g.hp==0:
    kills+=1
    defeated_enemies[key] = true
    sectors[g.id].deploy_after=elapsed+0.24

func _strike_reeds() -> void:
 var t:=_swing_progress()
 var active:=t>=float(_swing().active.x) and t<=float(_swing().active.y) if combo_step>0 and not empowered else attack_timer<=0.15 and attack_timer>=0.055
 if not active or not grounded:
  return
 var swing:=_swing()
 var launch:=empowered or combo_step>=COMBO.size()
 var damage:=_strike_damage()
 var hits:int=reeds.strike(_weapon_rect(),damage,520.0 if empowered else float(swing.push),float(swing.stun),launch,swing_hits)
 if hits>0:
  attack_landed=true
  for i in range(hits):
   _register_normal_hit()
  _impact(hero+Vector2(facing*95,-58),hits)

func _hurt() -> void:
 if invulnerable>0:
  return
 if chapter_number==1:
  # Knocked back and briefly frozen; the current combo is lost.
  var away:=signf(hero.x-hurt_from_x)
  if away==0.0: away=-facing
  hurt_push=away*430.0
  if grounded:
   vertical_speed=-250.0
  attack_timer=0.0
  combo_step=0
  combo_window=0.0
  hitstop=maxf(hitstop,0.09)
  _burst(hero-Vector2(0,55),Color("ef9269"),10)
 hp-=1
 invulnerable=1.35
 heal_timer=0
 damage_taken+=1
 shake=7
 audio.play("hurt")
 if hp<=0:
  deaths+=1
  phase=Phase.LOST
  arena_lock=Vector2.ZERO
  if exploration.inside:
   _show_panel("Пещера", "Отступай, когда соперник готовится к атаке. Затем отвечай копьём.", "К привалу")
  elif chapter_number == 1:
   _show_panel("Поднимись, Ерасыл", "Кабан мигает перед броском — перепрыгни его. Затем отвечай серией: J, J, J.", "К привалу")
  else:
   _show_panel("Отряд рассеян","Попробуй снова. Следи за замахом воина и тетивой лучника. Перепрыгни стрелу или отступи от замаха.","Повторить бой")

func _win() -> void:
 if chapter_number==1:
  super._win()
  return
 if victory_timer>=0:
  return
 victory_timer=0.0
 victory_line=["","Это была нелёгкая победа.","Я выдержал поединок. Теперь — к своим.","Путь свободен. Я иду дальше.","Я дал отряду время. Пора отступать."][chapter_number-1]
 phase=Phase.CINEMATIC
 _clear_input()
 audio.play("win")

func _tick_cinematic(dt:float) -> void:
 if chapter_number==1:
  super._tick_cinematic(dt)
  return
 if victory_timer>=0:
  victory_timer+=dt
  if victory_timer>=(6.5 if chapter_number==5 else 0.65 if chapter_number==2 else 1.8):
   _finish_level()

func _refresh_ui() -> void:
 super._refresh_ui()
 if is_instance_valid(objective_strip):
  objective_strip.visible=chapter_number==3 and duel=="bows" and phase==Phase.EXPLORE and countdown<=0 and not paused
  if objective_strip.visible:
   objective_strip.position=Vector2(440,30)
   objective_strip.size=Vector2(400,36)
   objective_strip.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
   objective_strip.text="ЛУК   %d / 3     ◆     ПРЫЖКИ   %d / 3" % [mini(3,boss_max_hp-boar_hp),passes]

func _draw() -> void:
 texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 if chapter_number==1:
  super._draw()
  if phase in [Phase.EXPLORE,Phase.FIGHT]:
   _draw_guard_sprites(get_viewport_rect().size.x)
   for arrow in arrows:
    art.arrow(self,arrow.p-Vector2(camera_x,0),signf(arrow.v))
  return
 if stage.is_empty():
  return
 if chapter_number==5 and phase==Phase.CINEMATIC and victory_timer>=4.5:
  chapter_screen.draw_story(self,5,victory_timer,false)
  draw_style_box(_style(Color("173b3bf2"),Color("edcf88")),Rect2(170,550,940,100))
  draw_multiline_string(ThemeDB.fallback_font,Vector2(195,582),"Жанибек: «В седло, батыр! Отряд уже за склоном».\nКабанбай принимает поводья и вместе с Жанибеком уходит в степь.",HORIZONTAL_ALIGNMENT_CENTER,890,22,-1,Color("fff0ca"))
  return
 if phase in [Phase.INTRO,Phase.OUTRO,Phase.ENCOUNTER]:
  var picture := [0,0,1,3,4][chapter_number-1] as int
  if chapter_number==5 and phase==Phase.ENCOUNTER:
   picture=5
  elif phase == Phase.ENCOUNTER or (chapter_number==3 and phase==Phase.OUTRO):
   picture=2
  elif phase==Phase.OUTRO:
   picture=[0,1,2,4,5][chapter_number-1]
  chapter_screen.draw_story(self,picture,clock,false)
  return
 var size := get_viewport_rect().size
 art.background(self,camera_x,size,chapter_number,WORLD_END)
 art.lakeside(self,stage.get("scenic_lakes",[]),camera_x,clock)
 art.settlement(self,camera_x,stage)
 if chapter_number>=4:
  _distant_troops(size.x)
 art.ground(self,camera_x,size.x,FLOOR_Y,route_gaps,route_depths,stage.get("doors",[]))
 for rect in route_platforms:
  art.platform(self,rect,camera_x,chapter_number,route_depths)
 _draw_scenic_rocks()
 _draw_layout_decor()
 for s in spikes:
  art.spikes(self,s,camera_x,FLOOR_Y)
 if chapter_number>=2:
  _draw_elder(Vector2(_elder_x()-camera_x,FLOOR_Y))
 for i in range(route_charms.size()):
  if not collected.has(i):
   art.asyk(self, route_charms[i] - Vector2(camera_x, 0), i)
 _draw_guard_sprites(size.x)
 if chapter_number==3 and duel in ["bows","spears"]:
  var moving := duel=="bows" or duel_mode in ["approach","thrust"]
  _rider(boar-Vector2(camera_x,0),arslan_dir,false,duel_attack_timer>0,duel=="bows",true,_army_color(),boar_stride,false,moving,duel_attack_timer)
 elif chapter_number==3 and defeated_enemies.has("arslan") and clock-defeated_at<2.8:
  _fallen_rider(boar-Vector2(camera_x,0),arslan_dir,clock-defeated_at,4)
 if _is_mounted() and (exploration.collapsing or exploration.remount_left>0):
  _draw_dismounted_transition()
 elif _is_mounted():
  var foot:=hero-Vector2(camera_x,0)
  var bow:=chapter_number==3 and duel=="bows"
  var tint:=Color("ffe3c9") if invulnerable>1.05 else Color.WHITE
  if hp<=0:
   if death_at<0:death_at=clock
   _fallen_rider(foot,facing,clock-death_at,2)
  elif not grounded:
   var jump_pose:=clampf((vertical_speed+HORSE_JUMP)*3.0/HORSE_JUMP,0.0,5.999)
   CharacterFrames.Cast.paint(self,"mount-weight",int(bow),jump_pose,foot,facing,1.24,tint)
  else:
   _rider(foot,facing,true,attack_timer>0 and not empowered,bow,false,tint,run_clock*6,true,stride_moving,attack_timer)
 else:
  _draw_hero(hero-Vector2(camera_x,0))
 _draw_super_strike(self, hero - Vector2(camera_x, 0), _is_mounted())
 for a in arrows:
  var p: Vector2=a.p-Vector2(camera_x,0)
  var dir:=signf(a.v)
  art.arrow(self,p,dir,atan2(a.get("vy",0.0),absf(a.v))*dir)
 for particle in particles:
  draw_rect(Rect2(particle.p-Vector2(camera_x,0),Vector2(4,4)),particle.color)
 _draw_victory_line()

func _body_blockers() -> Array:
 var result:=super._body_blockers()
 if chapter_number==1 and phase==Phase.EXPLORE:
  result.append_array(reeds.blockers())
 return result

func _draw_actors() -> void:
 if chapter_number==1 and phase in [Phase.EXPLORE,Phase.FIGHT]:
  reeds.draw(self,camera_x,clock)

func _draw_dismounted_transition()->void:
 var foot:=hero-Vector2(camera_x,0)
 if exploration.collapsing:
  var t:=clampf(exploration.collapse_time/.5,0,1)
  var horse:=Vector2(exploration.collapse_x-camera_x+facing*146*smoothstep(0,1,t),FLOOR_Y-44*sin(PI*t))
  CharacterFrames.Cast.paint(self,"saddled",0,t*5.99,horse,facing,1.25)
  _paint_drop(self,foot-Vector2(0,62*(1-smoothstep(0,.85,t))),_breakthrough_pose())
 else:
  var t:float=1.0-exploration.remount_left/exploration.REMOUNT_TIME
  CharacterFrames.Cast.paint(self,"saddled",0,5.9,foot,facing,1.25)
  var rider:=foot-Vector2(facing*44*(1-t),62*smoothstep(0,1,t))
  _paint_drop(self,rider,lerpf(4.0,2.0,t))

func _draw_guard_sprites(width:float) -> void:
 for g in guards:
  if g.hp<=0 and g.down>2.8:
   continue
  var p:=Vector2(g.x-camera_x,g.floor)
  if p.x < -260 or p.x>width+260:
   continue
  var state := "down" if g.hp<=0 else "hurt" if g.hit>0 else str(g.state)
  if g.mounted and g.hp<=0:
   _fallen_rider(p,g.facing,g.down)
  elif g.mounted:
   var preparation:=CharacterFrames.action_step(g.timer,BOW_WINDUP if g.bow else MELEE_WINDUP)*0.50 if state=="aim" else -1.0
   _rider(p,g.facing,false,state=="strike",g.bow,false,_army_color(),g.get("stride",0.0),false,g.moving,g.timer * 1.25,0,preparation)
  elif chapter_number == 1:
   var clip := "down" if state=="down" else "hurt" if state=="hurt" else "windup" if state in ["aim","strike"] else "run" if g.moving else "idle"
   var step := _guard_frame(g)
   character_frames.pose(self,"boar",clip,step,p,g.facing,Color("c9b8a0"),0.0,0.68)
  else:
   _infantry(p,g)

func _guard_frame(g: Dictionary) -> float:
 if g.hp<=0: return minf(g.down*9.0,5.999)
 if g.state=="aim": return character_frames.action_step(g.timer,BOW_WINDUP if g.bow else MELEE_WINDUP)
 if g.state=="strike": return character_frames.action_step(g.timer,0.24)
 if g.moving: return g.get("stride",0.0)
 return fposmod(g.age*5.0,6.0)

func _infantry(p:Vector2,g:Dictionary) -> void:
 var row:=3 if g.state=="strike" else 2 if g.state=="aim" else 1 if g.moving else 0
 _shadow(p,26)
 CharacterFrames.Cast.guard(self,p,g.facing,g.bow,row,_guard_frame(g),g.hit,g.down,g.hp<=0,.94,_army_color())

func _companion(p:Vector2,dir:float) -> void:
 _rider(p,dir,true,false,false,false,Color(0.78,0.76,0.60))
 draw_string(ThemeDB.fallback_font,p-Vector2(46,181),"ЖАНИБЕК",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("ffdb9b"))

func _rider(p: Vector2,dir: float,ally: bool,strike: bool,bow: bool,leader: bool,tint:=Color.WHITE,frame_step:float=-1,armored:=false,moving:=true,strike_left:=0.0,pitch:=0.0,preparation:float=-1.0) -> void:
 var step:=fposmod(clock*15,6.0) if frame_step<0 else frame_step
 var factor:=1.34 if leader else 1.24
 _shadow(p,64)
 var actor:="duelist" if leader else "batyr-ride" if ally else "guard-ride"
 var row:=(2 if bow else 0)+int(strike)
 if moving and strike:
  step=CharacterFrames.action_step(strike_left,.30)
  if not ally and not leader:step=3.0+step*.5
 if not moving:
  row=5 if bow else 4
  step=CharacterFrames.action_step(strike_left,.30) if strike else 0.0
  if preparation>=0:
   step=preparation
  elif strike and not ally and not leader:
   step=3.0+step*0.5
 if ally and armored and empowered and super_timer>0:
  actor="mounted-saber"
  row=0 if moving else 1
  step=CharacterFrames.action_step(super_timer,SUPER_EFFECT_TIME)
 elif ally and armored and drink_time>0:
  actor="kumys-drink"
  row=3
  step=CharacterFrames.action_step(drink_time,.85)
 CharacterFrames.Cast.paint(self,actor,row,step,p,dir,factor,tint,pitch*dir)

func _distant_troops(width:float) -> void:
 if chapter_number<3:
  return
 var count:=10 if chapter_number<5 else 14+mini(12,int(cover_time))
 var allies:=CharacterFrames.Cast.sheet("batyr-ride")
 var enemies:=CharacterFrames.Cast.sheet("guard-ride")
 var jumpers:=CharacterFrames.Cast.sheet("mount-weight")
 var cell:=Vector2.ONE*CharacterFrames.Cast.SIZE
 for i in range(count):
  var ally:=i%3==0
  var dir:=1.0 if ally else -1.0
  var distance:=clock*(22+i%4*4)
  var t:=distance*dir-camera_x*(0.22+i%3*0.035)
  var x:=fposmod(i*137.0+t,width+200)-100
  var travel:=fposmod(i*137.0+distance,320.0)
  var leap:=clampf((travel-120)/50.0,0.0,1.0) if chapter_number==4 else 0.0
  var y:=466.0+i%3*10-4.0*leap*(1.0-leap)*(16.0+i%3*4)
  var h:=29.0+i%3*8
  var strike := sin(clock*1.35+i*1.7)>0.55
  var row := int(strike)
  var texture:=allies if ally else enemies
  var frame:=posmod(floori(distance*12.0/(h*.92))+i,12)
  if leap>0 and leap<1:
   frame=clampi(floori(leap*12),0,11)
   if ally:
    texture=jumpers
    row=0
  draw_rect(Rect2(x-6*dir-5,y-3,10,3),Color(0.77,0.65,0.45,0.28))
  draw_set_transform(Vector2(x,y).round(),0,Vector2(dir,1))
  draw_texture_rect_region(texture,Rect2(-h*0.66,-h,h*1.35,h),Rect2(Vector2(frame,row)*cell,cell),Color(0.63,0.58,0.52,0.8))
 draw_set_transform(Vector2.ZERO)

func _army_color() -> Color:
 return [Color.WHITE,Color("b5c5d4"),Color("e6b8b5"),Color("d8c09b"),Color("a9b9b0")][chapter_number-1]

func _fallen_rider(p:Vector2,dir:float,time:float,row:int=3) -> void:
 var fade:=1.0 if row==2 else 1.0-smoothstep(1.9,2.8,time)
 _shadow(p,72)
 var tint:=Color.WHITE if row==2 else _army_color()
 CharacterFrames.Cast.paint(self,"mount-weight",row,minf(time*5.6,5.999),p,dir,1.34 if row==4 else 1.24,Color(tint,fade))
 if time<0.7:
  for i in range(6):
   draw_circle(p+Vector2((i-3)*13*(1+time),-7-sin(time*PI)*i),2+time*5,Color(0.67,0.53,0.34,(1-time/0.7)*0.45))

