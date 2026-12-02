@tool
extends Node2D
## Scene-authored level geometry. The same data drives preview and runtime.
## Terrain stays at Y=550; platforms and charms can move freely in both axes.

const Item = preload("res://scripts/editor/level_item.gd")
const Art = preload("res://scripts/level_art.gd")
const FLOOR_Y := 550.0
@export var world_length := 72000.0
@export var arena_start := 70000.0
@export var exit_x := 71400.0
const LABELS := {"rock":"КАМЕНЬ", "gap":"ПРОПАСТЬ", "platform":"ПЕРЕПРАВА", "guard":"ДОЗОР / ЗАСАДА", "charm":"АСЫК", "decor":"", "hero_spawn":"ГЕРОЙ", "elder":"СТАРЕЙШИНА", "boss_spawn":"БОСС", "spikes":"ШИПЫ","camp":"ЮРТА · ПОДКРЕПЛЕНИЕ","checkpoint":"ПРИВАЛ","stream":"РУЧЕЙ"}

@export_range(1, 5) var chapter_number := 1:
 set(value):
  chapter_number = value
  refresh_preview()
@export var preview_visible := true:
 set(value):
  preview_visible = value
  refresh_preview()
@export var show_guides := true:
 set(value):
  show_guides = value
  refresh_preview()

var _art: RefCounted
var _actor_banks: Dictionary = {}
var _preview_view := Transform2D.IDENTITY

func _ready() -> void:
 set_process(Engine.is_editor_hint())
 if Engine.is_editor_hint():
  texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
  refresh_preview()

func _process(_delta:float) -> void:
 if preview_visible and get_global_transform_with_canvas()!=_preview_view:
  _preview_view=get_global_transform_with_canvas()
  queue_redraw()

func refresh_preview() -> void:
 if Engine.is_editor_hint() and is_inside_tree():
  queue_redraw()

func _items() -> Array:
 var result: Array = []
 _collect(self, result)
 return result

func _collect(node: Node, result: Array) -> void:
 for child in node.get_children():
  if child.get_script() == Item:
   result.append(child)
  _collect(child, result)

func _item_position(item: Node2D) -> Vector2:
 var relative: Transform2D = item.transform
 var ancestor := item.get_parent()
 while ancestor != null and ancestor != self:
  if ancestor is Node2D:
   relative = ancestor.transform * relative
  ancestor = ancestor.get_parent()
 var p := relative.origin
 if item.kind in ["rock", "gap", "stream", "spikes", "guard", "hero_spawn", "elder", "boss_spawn","camp","checkpoint"] or (item.kind == "decor" and item.ground_locked):
  p.y = FLOOR_Y
 return p

func data() -> Dictionary:
 var result := {"doors":[],"lakes":[],"world_end":world_length,"arena_start":arena_start,"exit_x":exit_x,"ravines":[],"guard_specs":[],"checkpoints":[],"rocks":[], "gaps":[], "platforms":[], "guards":[], "spikes":[], "charms":[], "decor":[], "hero_spawn":Vector2(180,FLOOR_Y), "elder_x":480.0 if chapter_number == 1 else 380.0, "boss_spawn":Vector2(4680,FLOOR_Y)}
 result["supplies"] = []
 result["scenic_lakes"] = []
 result["streams"] = []
 var items := _items()
 for item in items:
  var p := _item_position(item)
  var size: Vector2 = item.dimensions
  match item.kind:
   "secret","passage":
    result.doors.append({"kind":item.kind,"at":p,"exit_offset":item.exit_offset,"guard_start":item.cave_first_guard_x,"guard_spacing":item.cave_guard_spacing})
   "lake":
    var span:=Vector2(p.x-size.x/2,p.x+size.x/2)
    result.lakes.append(span)
    result.gaps.append(span)
    var shallow := size.y <= 60.0
    result.ravines.append({"span":span,"depth":size.y if shallow else 0.0,"water":true})
   "stream":
    # A narrow creek across the trail: jump it or fall in and lose a heart.
    var creek:=Vector2(p.x-size.x/2,p.x+size.x/2)
    result.streams.append(creek)
    result.gaps.append(creek)
    result.ravines.append({"span":creek,"depth":0.0,"water":true})
   "scenic_lake":
    result.scenic_lakes.append(Rect2(p-Vector2(size.x*0.5,size.y+25),size))
   "rock":
    result.rocks.append(Rect2(p-Vector2(size.x/2,size.y),size))
   "gap":
    result.gaps.append(Vector2(p.x-size.x/2,p.x+size.x/2))
    result.ravines.append({"span":result.gaps.back(),"depth":item.ravine_depth})
   "platform":
    result.platforms.append(Rect2(p-Vector2(size.x/2,0),size))
   "guard","camp":
    result.guards.append(p.x)
    result.guard_specs.append({"at":p.x,"count":item.enemy_count,"camp":item.kind=="camp","floor":p.y,"archer_first":item.archer_first,"wave":item.boar_wave})
   "checkpoint":
    result.checkpoints.append(p.x)
   "spikes":
    result.spikes.append(Vector2(p.x-size.x/2,p.x+size.x/2))
   "charm":
    result.charms.append(p)
   "supply":
    result.supplies.append(p)
   "decor":
    result.decor.append({"name":item.prop_name,"at":p,"size":size,"clearance":item.clearance,"platform":item.platform_index,"offset":item.platform_offset})
   "hero_spawn":
    result.hero_spawn = p
   "elder":
    result.elder_x = p.x
   "boss_spawn":
    result.boss_spawn = p
 return result

func _draw() -> void:
 if not Engine.is_editor_hint() or not preview_visible:
  return
 if _art == null:
  _art = Art.new()
 var layout := data()
 layout.ravines=preload("res://scripts/landform.gd").covered_trail(layout.ravines,layout.doors)
 var home_spans := preload("res://scripts/landform.gd").yurt_clearance(layout.decor,layout.doors)
 _art.background(self,0,Vector2(world_length,720),chapter_number,world_length)
 _art.lakeside(self,layout.scenic_lakes,0,0)
 _art.settlement(self,0,layout)
 _art.ground(self,0,world_length,FLOOR_Y,layout.gaps,layout.ravines,layout.doors)
 for lake in layout.lakes:
  draw_rect(Rect2(lake.x,FLOOR_Y+14,lake.y-lake.x,210),Color("287b9d"))
 for x in layout.checkpoints:
  _art.cairn(self,Vector2(x,preload("res://scripts/landform.gd").surface(x,layout.ravines,FLOOR_Y)),false,0)
 for decor in layout.decor:
  if decor.name=="yurt": continue
  var at:Vector2=decor.at
  if decor.name in ["rock","tree","dead_tree"] and not preload("res://scripts/landform.gd").clear_of_yurts(at.x,decor.size.x*0.5,home_spans):
   continue
  at.y=preload("res://scripts/landform.gd").surface(at.x,layout.ravines,FLOOR_Y)
  var support:int=int(decor.get("platform",-1))
  if support>=0 and support<layout.platforms.size():
   at=layout.platforms[support].position+Vector2(decor.get("offset",0.0),0)
  if decor.name!="banner" and (support>=0 or _clear(decor.at.x,decor.clearance,layout.gaps)):
   _art.prop(self,decor.name,at,decor.size)
 for rect in layout.rocks:
  if preload("res://scripts/landform.gd").clear_of_yurts(rect.get_center().x,rect.size.x*0.5,home_spans):
   _art.scenic_rock(self,rect,0,preload("res://scripts/landform.gd").surface(rect.get_center().x,layout.ravines,FLOOR_Y))
 for rect in layout.platforms:
  _art.platform(self,rect,0,chapter_number,layout.ravines)
 for p in layout.supplies:
  _art.supply(self, p, 0.0)
 for span in layout.spikes:
  _art.spikes(self,span,0,FLOOR_Y)
 for i in range(layout.charms.size()):
  var at := preload("res://scripts/landform.gd").collectible_position(layout.charms[i], layout.platforms, layout.ravines)
  _art.asyk(self, at, i)
 for x in layout.guards:
  if chapter_number==1:
   _draw_actor("boar",0,Vector2(x,FLOOR_Y),-1)
   continue
  _preview_actor("enemy",Vector2(x,preload("res://scripts/landform.gd").surface(x,layout.ravines,FLOOR_Y)),-1)
 _preview_actor("hero",layout.hero_spawn,1)
 if chapter_number<=2:
  _draw_actor("elder",0,Vector2(layout.elder_x,FLOOR_Y),1)
 if chapter_number==1:
  _draw_actor("boar",0,layout.boss_spawn,-1)
 elif chapter_number==3:
  _preview_actor("enemy",layout.boss_spawn,-1)
 if chapter_number == 1:
  _art.prop(self,"practice_dummy",Vector2(1410,FLOOR_Y),Vector2(105,145))
  for i in range(3):
   _draw_actor("horse",0,Vector2(layout.boss_spawn.x+465+[0,238,491][i],FLOOR_Y),1)
 if show_guides:
  _draw_guides()

func _clear(x: float, half_width: float, gaps: Array) -> bool:
 for gap in gaps:
  if x+half_width>gap.x and x-half_width<gap.y:
   return false
 return true

func _draw_actor(kind: String, index: int, at: Vector2, facing: float) -> void:
 if not _actor_banks.has(kind):
  var path := "res://art/animation/baked/%s.res" % kind
  _actor_banks[kind] = load(path) if ResourceLoader.exists(path) else null
 var frames: SpriteFrames = _actor_banks[kind]
 if frames == null or not frames.has_animation("all"):
  return
 index = posmod(index,frames.get_frame_count("all"))
 var info: Array = frames.get_meta("frame_info",[])
 var bank: Dictionary = frames.get_meta("bank_info",{})
 if info.size() <= index:
  return
 var frame: Dictionary = info[index]
 var bounds: Rect2i = frame.bounds
 var factor: float = bank.get("scale",1.0)
 var offset := Vector2(float(bounds.position.x)-float(frame.anchor_x),-float(bounds.size.y))
 draw_set_transform(at.round(),0,Vector2(facing*factor,factor))
 draw_texture_rect(frames.get_frame_texture("all",index),Rect2(offset,Vector2(bounds.size)),false)
 draw_set_transform(Vector2.ZERO)

func _draw_guides() -> void:
 var font := ThemeDB.fallback_font
 draw_line(Vector2(0,FLOOR_Y),Vector2(world_length,FLOOR_Y),Color(0.7,1,0.7,0.35),1)
 draw_line(Vector2(arena_start,0),Vector2(3900,810),Color(1,0.6,0.3,0.55),2)
 draw_string(font,Vector2(arena_start+10,35),"АРЕНА",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("f5d899"))
 for item in _items():
  var p := _item_position(item)
  var color := Color("8ae9df")
  var rect := Rect2(p-Vector2(item.dimensions.x/2,item.dimensions.y),item.dimensions)
  if item.kind in ["gap","spikes","stream"]:
   color = Color("f5a380")
   rect = Rect2(p-Vector2(item.dimensions.x/2,0),Vector2(item.dimensions.x,100))
  elif item.kind == "platform":
   rect.position = p-Vector2(item.dimensions.x/2,0)
  if item.kind in ["rock","platform","gap","spikes"]:
   draw_rect(rect,Color(color,0.75),false,1)
  draw_line(p-Vector2(7,0),p+Vector2(7,0),color,2)
  draw_line(p-Vector2(0,7),p+Vector2(0,7),color,2)
  if item.kind != "decor":
   var text: String = LABELS.get(item.kind,item.kind)
   draw_string(font,p+Vector2(8,19),text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
 for x in range(0,int(world_length)+1,1000):
  draw_line(Vector2(x,790),Vector2(x,800),Color("a2b9a8"),1)
  draw_string(font,Vector2(x+4,815),str(x),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("cedbcc"))

func _preview_actor(kind:String,at:Vector2,facing:int) -> void:
 if chapter_number in [2,3]:
  var tex:Texture2D=load("res://art/animation/riders.png")
  var cell:=tex.get_size()/Vector2(6,4)
  draw_set_transform(at,0,Vector2(facing,1))
  draw_texture_rect_region(tex,Rect2(-122,-183,244,200),Rect2(Vector2(0,0 if kind=="hero" else 2)*cell,cell))
  draw_set_transform(Vector2.ZERO)
 elif kind=="enemy":
  var tex:Texture2D=load("res://art/animation/infantry.png")
  var cell:=tex.get_size()/Vector2(6,4)
  draw_set_transform(at,0,Vector2(facing,1))
  draw_texture_rect_region(tex,Rect2(-75,-144,150,150),Rect2(Vector2.ZERO,cell))
  draw_set_transform(Vector2.ZERO)
 elif kind=="hero":
  var bank:="hero" if chapter_number==1 else "hero-veteran"
  var frames:SpriteFrames=load("res://art/animation/actions/"+bank+".res")
  var age_scale:float=1.04 if chapter_number==5 else 1.0
  draw_set_transform(at,0,Vector2(facing*age_scale,age_scale))
  draw_texture(frames.get_frame_texture("idle",0),Vector2(-195,-185))
  draw_set_transform(Vector2.ZERO)
 else:
  _draw_actor(kind,0,at,facing)
