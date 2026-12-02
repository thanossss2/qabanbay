extends Node2D
## Shared touch interactions, safe water recoil and optional healing rooms.
var game:Node2D
var interior:Texture2D=preload("res://art/animation/yurt-interior.png")
const CAVE_ART := preload("res://art/animation/limestone-gallery.png")
const CAVE_WIDTH := 3240.0
const CAVE_EXIT := 3050.0
const CAVE_REWARD := 2950.0
const ROOM_FLOOR := 570.0
const CAVE_HALL_EDGES := Vector2(1000, 1930)
var inside:=false
var room:Dictionary={}
var collapsing:=false
var collapse_time:=0.0
var collapse_x:=0.0
var collapse_door:Dictionary={}
var collapse_basin:Dictionary={}
const CRACK_TIME:=0.14
var cleared:Dictionary={}
var room_x:=200.0
var room_y:=570.0
var room_vy:=0.0
var room_grounded := true
var entry_fall:=false
var landing_left:=0.0
var remount_left:=0.0
const LANDING_TIME:=0.30
const REMOUNT_TIME:=0.44
var room_camera_x := 0.0
var room_jump:=false
var room_attack_held:=false
var cave_guards:Array[Dictionary]=[]
var cave_arrows: Array[Dictionary] = []
var drink:=false
var drunk:=false
var bounce:=0.0
var bounce_from:=Vector2.ZERO
var safe:=Vector2(180,550)
var safe_platform:=-1
var water_flash:=0.0
var effect:=0.0
var door_open:=0.0
var message:=""

func setup(owner_game:Node2D)->void:
 game=owner_game

func reset()->void:
 queue_redraw()
 collapsing=false
 entry_fall=false
 landing_left=0
 remount_left=0
 collapse_time=0.0
 game.route_depths=game.Land.covered_trail(game.stage.get("ravines",[]),game.stage.get("doors",[]))
 inside=false
 bounce=0
 cleared.clear()
 safe=game.hero
 safe_platform=-1

func enter(entry:Dictionary, falling := false, from_right := false)->void:
 if entry.kind=="secret" and entry.at.x-340>game.checkpoint_x:
  game.checkpoint=true
  game.checkpoint_x=entry.at.x-340
  game.checkpoint_y=game._floor_at(game.checkpoint_x)
 queue_redraw()
 inside=true
 room=entry
 room_x=1080.0 if from_right else 200.0
 room_y=185.0 if falling else ROOM_FLOOR
 room_vy=300.0 if falling else 0.0
 room_grounded = not falling
 entry_fall=falling
 landing_left=0
 remount_left=0
 room_camera_x = 0.0
 room_jump=false
 room_attack_held=false
 cave_guards.clear()
 cave_arrows.clear()
 if entry.kind=="secret" and game.chapter_number!=1 and not cleared.has(str(entry.at.x)):
  var first_x:float=entry.get("guard_start",460.0)
  var second_x := clampf(first_x + float(entry.get("guard_spacing", 440.0)) + 480.0, 1210.0, 1540.0)
  var starts := [first_x, second_x, 2190.0, 2650.0]
  var zones := [Vector2(275, 730), Vector2(1130, 1580), Vector2(1995, 2325), Vector2(2480, 2725)]
  var gates := [835.0, 1675.0, 2410.0, 2800.0]
  for index in range(starts.size()):
   var wildlife: bool = game.chapter_number == 1
   cave_guards.append({"x": starts[index], "zone": zones[index], "gate": gates[index], "hp": (3 if wildlife else 4) if index < 2 else (4 if wildlife else 5), "bow": not wildlife and index == 1, "wildlife": wildlife, "state": "wait", "timer": 0.55, "hit": 0.0, "down": 0.0})
   var key := "cave_%s_%d" % [entry.at.x,index]
   if game.defeated_enemies.has(key):
    cave_guards.back().hp = 0
    cave_guards.back().down = 3.0
 drunk=cleared.has(str(entry.at.x))
 drink=not drunk and cave_guards.all(func(g):return g.hp<=0)
 game.attack_timer=0
 game.super_timer=0
 game.air_kick=false
 if entry.kind!="passage":game._clear_input()
 door_open=0.4
 if not falling:game.audio.play("gate")
 message="Выход справа" if drunk else "Торсык с кумысом · подойди, чтобы выпить" if drink else "Под землёй · победи соперников, чтобы найти кумыс"

func leave(right:bool)->void:
 queue_redraw()
 inside=false
 var exit_offset:float=room.get("exit_offset",0.0)
 var x:float=room.at.x+(220 if right and room.kind=="passage" else exit_offset if right and exit_offset>0 else -340.0 if room.kind=="secret" and exit_offset>=300.0 else -90)
 game.hero=Vector2(x,game._floor_at(x))
 game.vertical_speed=0
 game.grounded=true
 game.facing=1.0 if right else -1.0
 entry_fall=false
 landing_left=0
 remount_left=REMOUNT_TIME if game._is_mounted() else 0.0
 game.air_kick=false
 game.invulnerable=1
 if room.kind!="passage":game._clear_input()
 game.audio.play("gate")

func _move_in_room(delta: float, movement: float, sprinting: bool) -> void:
 var cavern: bool = room.kind == "secret"
 var jumping: bool = game._held("jump")
 if jumping and not room_jump and room_grounded and landing_left<=0 and game.attack_timer<=0:
  room_vy = -game.CAVE_JUMP
  game.audio.play("jump")
 room_jump = jumping
 room_x = clampf(room_x + movement * (260.0 if sprinting else 185.0) * delta, 90.0, CAVE_EXIT if cavern else 1180.0)
 game.dive_previous_y = room_y
 room_vy += game.GRAVITY * delta
 var next_y := room_y + room_vy * delta
 room_grounded = room_vy >= 0.0 and next_y >= ROOM_FLOOR
 room_y = ROOM_FLOOR if room_grounded else next_y
 if room_grounded:
  if entry_fall:
   entry_fall=false
   landing_left=LANDING_TIME
   game.audio.play("land")
  room_vy = 0.0

func step(dt:float)->bool:
 effect=maxf(0,effect-dt)
 water_flash=maxf(0,water_flash-dt)
 door_open=maxf(0,door_open-dt)
 landing_left=maxf(0,landing_left-dt)
 queue_redraw()
 if remount_left>0:
  remount_left=maxf(0,remount_left-dt)
  game.elapsed+=dt
  return true
 if collapsing:
  game.elapsed+=dt
  collapse_time+=dt
  if collapse_time>=CRACK_TIME:
   if collapse_basin.covered:
    collapse_basin.covered=false
    collapse_basin.span=Vector2(collapse_x-110,collapse_x+116)
    game.grounded=false
    game.audio.play("break")
    game.shake=3
   game.vertical_speed+=game.GRAVITY*dt
   game.hero+=Vector2(24*game.facing,game.vertical_speed)*dt
   if game.hero.y>=game.FLOOR_Y+150:
    var speed:float=game.vertical_speed
    collapsing=false
    enter(collapse_door,true)
    room_x=clampf(game.hero.x-game.camera_x,170,530)
    if not cave_guards.is_empty():
     cave_guards[0].x=clampf(maxf(cave_guards[0].x,room_x+180),cave_guards[0].zone.x,cave_guards[0].zone.y)
    room_vy=speed
    door_open=0.24
  return true
 if inside:
  game.elapsed+=dt
  game.attack_timer=maxf(0,game.attack_timer-dt)
  game.super_timer=maxf(0,game.super_timer-dt)
  game.invulnerable=maxf(0,game.invulnerable-dt)
  var movement:=float(game._held("right"))-float(game._held("left"))
  var sprinting: bool = game._wants_to_sprint(movement)
  var old_x := room_x
  _move_in_room(dt, movement*(0.20 if landing_left>0 or entry_fall else 1.0), sprinting)
  if game.phase == game.Phase.LOST:
   return true
  if movement!=0:
   game.facing=signf(movement)
  if game.attack_timer<=0 and landing_left<=0:
   if game._held("power") and game.super_charge_hits>=game.SUPER_REQUIRED_HITS and room_grounded:game._attack(true)
   elif game._held("attack") and (room_grounded or not room_attack_held):game._attack()
  room_attack_held=game._held("attack")
  if not entry_fall and landing_left<=0:_cave_fight(dt)
  _step_cave_arrows(dt)
  if room.kind == "secret":
   room_camera_x = lerpf(room_camera_x, clampf(room_x - 450.0, 0.0, CAVE_WIDTH - 1280.0), minf(1.0, 7.0 * dt))
  game._step_stride(dt, absf(room_x - old_x), sprinting, room_grounded)
  if game.phase==game.Phase.LOST:return true
  var reward_x := CAVE_REWARD if room.kind == "secret" else 680.0
  var guards_clear:=cave_guards.all(func(g):return g.hp<=0)
  if room_grounded and guards_clear and drink and absf(room_x-reward_x)<55:
   drink=false;drunk=true
   game._start_drink(game.MAX_HP)
   game.heal_timer=0
   cleared[str(room.at.x)]=true
   effect=1.2
   game.audio.play("pickup")
   message="Здоровье полностью восстановлено · выход справа"
  if door_open<=0.0 and room_grounded and movement!=0:
   if room_x<=104 and movement<0: leave(false)
   elif room_x>=(CAVE_EXIT-14 if room.kind=="secret" else 1166) and movement>0 and (room.kind!="secret" or guards_clear): leave(true)
  if room_grounded and game.air_kick:
   game.air_kick=false
   game.attack_timer=0
  return true
 if bounce>0:
  bounce=maxf(0,bounce-dt)
  var t:=1.0-bounce/0.85
  var target:=safe
  if safe_platform>=0:target=Vector2(game.route_platforms[safe_platform].get_center().x,game.route_platforms[safe_platform].position.y)
  game.hero=bounce_from.lerp(target,t)-Vector2(0,sin(t*PI)*145)
  game.vertical_speed=0
  game.grounded=bounce<=0
  return true
 return false

func after_motion(previous_x:float)->void:
 if inside or collapsing:return
 for entry in game.stage.get("doors",[]):
  if entry.kind=="passage":
   var x:float=entry.at.x
   var crossed:=maxf(previous_x,game.hero.x)>=x-16 and minf(previous_x,game.hero.x)<=x+16
   if game.grounded and crossed and not is_equal_approx(previous_x,game.hero.x) and absf(game.hero.y-entry.at.y)<90:
    enter(entry,false,previous_x>game.hero.x)
    return
   continue
  if entry.kind!="secret" or absf(game.hero.x-entry.at.x)>230.0:continue
  for basin in game.route_depths:
   if basin.get("door_x",INF)!=entry.at.x:continue
   if basin.covered and game.grounded:
    collapsing=true
    collapse_time=0.0
    collapse_x=game.hero.x
    collapse_door=entry
    collapse_basin=basin
    game.attack_timer=0.0
    game.super_timer=0.0
    game.vertical_speed=0.0
    game.audio.play("platform")
    return
   if not basin.covered and not cleared.has(str(entry.at.x)) and game.hero.y>game.FLOOR_Y+72:
    enter(entry,true)
    return
 if game.grounded:
  safe=game.hero
  safe_platform=-1
  for i in range(game.route_platforms.size()):
   var platform:Rect2=game.route_platforms[i]
   if absf(platform.position.y-game.hero.y)<1 and game.hero.x+17>platform.position.x and game.hero.x-17<platform.end.x:safe_platform=i
 for lake in game.stage.get("lakes",[]):
  if game.hero.x>lake.x and game.hero.x<lake.y and game.hero.y>game.FLOOR_Y+18 and water_flash<=0 and not game._in_shallows(game.hero.x):
   bounce_from=game.hero
   bounce=0.85
   water_flash=1.5
   game.hp=maxi(0,game.hp-1)
   game.heal_timer=0
   game.invulnerable=1.5
   game.damage_taken+=1
   game.audio.play("water")
   if game.hp==0:
    game.phase=game.Phase.LOST
    game._show_panel("Отдохни у привала","Перепрыгивай между секциями мостков. Вода отнимает сердце.","К чекпойнту")
   break

func _draw()->void:
 if not is_instance_valid(game):return
 if inside:
  _draw_room()
  return
 if game.phase not in [game.Phase.EXPLORE,game.Phase.FIGHT]:return
 var offset:=Vector2(game.camera_x,game.camera_y)
 if collapsing:
  _draw_collapse(Vector2(collapse_x,game.FLOOR_Y)-offset)
  var occlusion:=smoothstep(74,147,game.hero.y-game.FLOOR_Y)
  if occlusion>0:draw_rect(Rect2(0,0,1280,720),Color(.11,.072,.044,occlusion))
 for lake in game.stage.get("lakes",[]):
  if lake.y<game.camera_x or lake.x>game.camera_x+1280:continue
  var left:float=maxf(-20,lake.x-game.camera_x)
  var right:float=minf(1300,lake.y-game.camera_x)
  var y:float=game.FLOOR_Y+1-game.camera_y
  var shallow: bool = game._in_shallows((lake.x+lake.y)*0.5)
  var depth:=44.0 if shallow else 180.0
  var bed:=PackedVector2Array()
  var bed_uv:=PackedVector2Array()
  for i in range(25):
   var px:float=lerpf(left,right,i/24.0)
   var world_t:float=clampf((px+game.camera_x-lake.x)/(lake.y-lake.x),0,1)
   var py:float=y+12+22*sin(world_t*PI) if shallow else y+52+44*sin(world_t*PI)
   bed.append(Vector2(px,py))
   bed_uv.append(Vector2((px+game.camera_x)/512,(py+game.camera_y)/512))
  var bed_bottom: float = y + depth + (19.0 if shallow else 90.0)
  bed.append(Vector2(right, bed_bottom))
  bed_uv.append(Vector2((right+game.camera_x)/512, (bed_bottom+game.camera_y)/512))
  bed.append(Vector2(left, bed_bottom))
  bed_uv.append(Vector2((left+game.camera_x)/512, (bed_bottom+game.camera_y)/512))
  texture_repeat=CanvasItem.TEXTURE_REPEAT_MIRROR
  var bed_tint := Color("#968772") if game.chapter_number <= 3 else Color("#b5a174")
  draw_colored_polygon(bed,bed_tint,bed_uv,preload("res://art/animation/sand-ground.png"))
  var surface:=PackedVector2Array()
  var shades:=PackedColorArray()
  for i in range(25):
   var px:float=lerpf(left,right,i/24.0)
   surface.append(Vector2(px,y+sin((px+game.camera_x)*.022+game.clock*1.4)*1.4))
   shades.append(Color("45a6b4b8"))
  surface.append(Vector2(right,y+depth));shades.append(Color("31798355"))
  surface.append(Vector2(left,y+depth));shades.append(Color("31798355"))
  draw_polygon(surface,shades)
  for i in range(int((right-left)/90)):
   var px:float=left+30+i*90
   var ripple:=sin(game.clock*1.4+i)*2
   draw_polyline(PackedVector2Array([Vector2(px,y+6+ripple),Vector2(px+15,y+5+ripple),Vector2(px+33,y+7+ripple)]),Color("c0e7df88"),1.5,true)
 if water_flash>0:
  var p:Vector2=bounce_from-offset
  for i in range(9):
   var t:=1.5-water_flash
   draw_circle(p+Vector2((i-4)*12*t,-sin(t*PI/1.5)*70),3,Color("9fe5ef"))
 # Light, sparse rolling tumbleweeds belong to the world, never to the collider.
 for i in range(0):
  var x:=fposmod(game.camera_x*0.18+game.clock*65+i*813,1550)-120
  var p:=Vector2(x,game.FLOOR_Y-game.camera_y-12)
  draw_set_transform(p,game.clock*2+i)
  game.art.prop(self,"tumbleweed",Vector2.ZERO,Vector2(32,32))
  draw_set_transform(Vector2.ZERO)

func _draw_collapse(origin:Vector2)->void:
 var fall:=maxf(0.0,collapse_time-CRACK_TIME)
 for i in range(7):
  var local_x:float=(i-3)*27.0
  var base:=origin+Vector2(local_x,0)
  if fall<=0:
   if absi(i-3)<=ceili(3*collapse_time/CRACK_TIME):
    draw_polyline(PackedVector2Array([base,base+Vector2(-4,5),base+Vector2(1,9),base+Vector2(-2,16)]),Color("49301f"),2)
   continue
  base+=Vector2(local_x*fall*.46,fall*fall*(650+i%3*125)+fall*(i%4)*22)
  draw_set_transform(base.round(),fall*(i-3)*.48)
  var face:=PackedVector2Array([Vector2(-15,0),Vector2(13,0),Vector2(10,11),Vector2(-3,18+i%3*4),Vector2(-14,10)])
  draw_colored_polygon(face,Color("925c39") if i%2==0 else Color("aa7549"))
  draw_line(Vector2(-14,1),Vector2(12,1),game.art._grass_color(game.chapter_number),4)
  draw_rect(Rect2(7,19+fall*21,4,3),Color("a98159"))
  draw_set_transform(Vector2.ZERO)

func _draw_room()->void:
 var camera := Vector2(room_camera_x, 0)
 var cavern: bool = room.kind == "secret"
 if room.kind=="passage":
  draw_texture_rect(interior,Rect2(0,0,1280,720),false)
  for index in range(12):
   var fleck := Vector2(460+fposmod(index*59+game.clock*(9+index%4),350),170+fposmod(index*39-game.clock*11,345))
   draw_rect(Rect2(fleck.round(),Vector2(2,2)),Color(1.0,0.83,0.53,0.16+0.10*sin(game.clock*2+index)))
 else:
  # In the panorama the path is centred at 74.5% of its height.
  draw_texture_rect(CAVE_ART,Rect2(-room_camera_x,0,CAVE_WIDTH,ROOM_FLOOR/.745),false)
  # Both passage mouths are painted directly into the limestone wall.
 var reward_x := (CAVE_REWARD if cavern else 680.0) - room_camera_x
 for guard in cave_guards:_draw_guard(guard)
 for arrow in cave_arrows:
  game.art.arrow(self, Vector2(arrow.x - room_camera_x, 491), signf(arrow.velocity))
 if drink:
  game.art.prop(self,"kumys",Vector2(reward_x,570),Vector2(47,72))
 var foot:=Vector2(room_x,room_y)-camera
 if entry_fall or landing_left>0:
  var weight:=clampf((room_y-185.0)/(ROOM_FLOOR-185.0),0,1)
  var pose:=lerpf(2.0,3.6,weight) if entry_fall else lerpf(4.0,5.999,1.0-landing_left/LANDING_TIME)
  game._paint_drop(self,foot,pose)
  if landing_left>0:
   var t:=1.0-landing_left/LANDING_TIME
   for i in range(6):
    var side:float=-1.0 if i%2==0 else 1.0
    var dust:=foot+Vector2(side*(10+t*(21+i*3)),-4-sin(PI*t)*(4+i%3*4))
    draw_rect(Rect2(dust.round(),Vector2(3,2)),Color(.72,.61,.45,1-t))
 else:
  game._paint_hero(self,foot,room_grounded,room_vy,game.CAVE_JUMP)
 game._draw_super_strike(self, Vector2(room_x, room_y) - camera, false)
 if door_open>0:
  var fade:=smoothstep(0,.24 if entry_fall else .40,door_open)
  draw_rect(Rect2(0,0,1280,720),Color(.11,.072,.044,fade))
 if effect>0 and drunk:
  for i in range(8):draw_circle(Vector2(room_x+sin(i)*35,540-fposmod(game.clock*60+i*17,120))-camera,3,Color("a4eac0"))

func _cave_fight(dt:float)->void:
 var active := -1
 for i in range(cave_guards.size()):
  var guard:Dictionary=cave_guards[i]
  guard.hit=maxf(0,guard.hit-dt)
  if guard.hp<=0:
   guard.down+=dt
  elif active < 0:
   active = i
 if active < 0:
  return
 var guard := cave_guards[active]
 room_x = minf(room_x, guard.gate - 22.0)
 var dx: float = room_x - guard.x
 if guard.state=="wait" and absf(dx)>10:guard.facing=signf(dx)
 guard.moving = false
 if absf(dx) < 730.0 or guard.state!="wait":
  guard.timer -= dt
  match guard.state:
   "wait":
    var reach := 245.0 if guard.bow else 112.0
    if absf(dx) > reach + 10.0:
     var next_x := move_toward(guard.x, room_x - signf(dx) * reach, dt * (255.0 if guard.wildlife else 235.0))
     next_x = clampf(next_x, maxf(110.0,guard.zone.x-180), guard.zone.y)
     guard.moving = not is_equal_approx(guard.x, next_x)
     guard.stride = fposmod(float(guard.get("stride",0.0)) + absf(next_x-guard.x)*6.0/88.0,6.0)
     guard.x = next_x
    if absf(dx) < (325.0 if guard.bow else 155.0) and guard.timer <= 0.0:
     guard.state = "windup"
     guard.timer = game.BOW_WINDUP if guard.bow else game.MELEE_WINDUP
   "windup":
    if guard.timer <= 0.0:
     guard.state = "strike"
     guard.timer = 0.24
     if guard.bow:
      var direction:float=guard.get("facing",-1.0)
      cave_arrows.append({"x": guard.x + direction * 30.0, "velocity": direction * 360.0, "life": 1.5})
      game.audio.play("bow")
     elif absf(dx) < 160.0 and dx*float(guard.get("facing",-1.0))>=-12 and room_y > 500.0:
      game._hurt()
   "strike":
    if guard.timer <= 0.0:
     guard.state = "wait"
     guard.timer = (0.84 if guard.bow else 0.64)/game.REENGAGE_FACTOR
 if game.phase == game.Phase.LOST:
  return
 var key := "cave_guard_%d" % active
 var attack_active: bool = game.attack_timer > 0.0 if game.air_kick else game.attack_timer <= 0.24 and game.attack_timer >= 0.06
 if not attack_active or game.swing_hits.has(key):
  return
 var reach := 235.0 if game.empowered else 150.0
 var weapon := Rect2(room_x + (0.0 if game.facing > 0 else -reach), room_y - 110, reach, 110)
 if game.air_kick:
  var top := minf(room_y, game.dive_previous_y) - 5.0
  weapon = Rect2(room_x - 38, top, 76, room_y + 55.0 - top)
 var body := Rect2(guard.x - 39, 495, 78, 75) if guard.wildlife else Rect2(guard.x - 30, 450, 60, 120)
 if not weapon.intersects(body):
  return
 game.swing_hits[key] = true
 guard.hp = 0 if game.empowered else maxi(0,guard.hp-1)
 guard.hit = 0.2
 if guard.hp>0 and guard.state=="windup" and game.elapsed>=float(guard.get("brace_until",0)):
  guard.state="wait"
  guard.timer=.16
  guard.brace_until=game.elapsed+1.15
 game.audio.play("hit")
 if guard.hp == 0:
  game.defeated_enemies["cave_%s_%d" % [room.at.x,active]] = true
  var count := active + 1
  drink = count == cave_guards.size()
  message = "Путь открыт · забери кумыс в дальнем зале" if drink else "Соперники %d / %d · проход открыт" % [count, cave_guards.size()]

func _step_cave_arrows(delta: float) -> void:
 for index in range(cave_arrows.size() - 1, -1, -1):
  var arrow := cave_arrows[index]
  var before: float = arrow.x
  arrow.x += arrow.velocity * delta
  arrow.life -= delta
  var near := room_x + 16.0 >= minf(before, arrow.x) and room_x - 16.0 <= maxf(before, arrow.x)
  if near and room_y > 496.0 and room_y < 601.0:
   cave_arrows.remove_at(index)
   game._hurt()
  elif arrow.life <= 0.0:
   cave_arrows.remove_at(index)

func _draw_guard(guard:Dictionary)->void:
 if guard.hp<=0 and guard.down>1.6:return
 var row:=3 if guard.state=="strike" else 2 if guard.state=="windup" else 1 if guard.get("moving", false) else 0
 var step:=fposmod(game.clock*4.5+guard.gate*0.013,6.0)
 if guard.hp<=0: step=minf(guard.down*9.0,5.999)
 elif row==3: step=game.character_frames.action_step(guard.timer,0.24)
 elif row==2: step=game.character_frames.action_step(guard.timer,game.BOW_WINDUP if guard.bow else game.MELEE_WINDUP)
 elif row==1: step=guard.get("stride",0.0)
 var p:=Vector2(guard.x - room_camera_x, ROOM_FLOOR)
 if p.x < -120 or p.x > 1400:
  return
 var direction:float=guard.get("facing",-1.0)
 if guard.wildlife:
  var clip := "down" if guard.hp <= 0 else "hurt" if guard.hit > 0 else "windup" if guard.state == "windup" else "run" if guard.get("moving", false) or guard.state == "strike" else "idle"
  game.character_frames.pose(self, "boar", clip, step, p, direction, Color("ffc2aa") if guard.hit > 0 else Color("bca88d"), 0.0, 0.62)
  return
 game.CharacterFrames.Cast.guard(self,p,direction,guard.bow,row,step,guard.hit,guard.down,guard.hp<=0,game.CharacterFrames.Cast.HERO_SCALE[game.chapter_number-1],game._army_color())
