@tool
extends RefCounted
## All sheets use twelve exposures per action and the same padded sole pivot.
const SIZE := 192
const SOLE := Vector2(96,184)
const HERO_SCALE := [0.79,1.0,1.0,1.08,1.08]
const HERO_ROWS := {"idle":0,"run":1,"dodge":1,"jump":2,"land":2,"kick":2,"attack":3,"hurt":4,"super":5}
const ELDER_ROWS := {"idle":0,"talk":1,"point":2,"bless":2}
const BOAR_ROWS := {"idle":0,"run":1,"windup":2,"recover":2,"hurt":3,"down":3}
static var sheets:Dictionary={}

static func sheet(actor:String)->Texture2D:
 if not sheets.has(actor):
  sheets[actor]=load("res://art/animation/cast/%s.png"%actor)
 return sheets[actor]

static func paint(canvas:CanvasItem,actor:String,row:int,phase:float,foot:Vector2,facing:float,factor:float=1.0,tint:=Color.WHITE,angle:=0.0)->void:
 var column:=posmod(floori(phase*2.0),12)
 canvas.draw_set_transform(foot.round(),angle,Vector2(facing*factor,factor))
 canvas.draw_texture_rect_region(sheet(actor),Rect2(-SOLE,Vector2.ONE*SIZE),Rect2(column*SIZE,row*SIZE,SIZE,SIZE),tint)
 canvas.draw_set_transform(Vector2.ZERO)

static func hero_name(chapter:int)->String:
 return "youth" if chapter==1 else "adult" if chapter<=3 else "veteran"

static func guard(canvas:CanvasItem,foot:Vector2,facing:float,bow:bool,row:int,phase:float,hit:float,down:float,defeated:bool,factor:float,tint:Color)->void:
 if defeated:
  var fade:=1.0-smoothstep(1.1,2.0,down)
  paint(canvas,"fallen",4 if bow else 3,minf(down*7.4,5.999),foot,facing,factor,Color(tint,fade))
 else:
  paint(canvas,"archer" if bow else "infantry",row,phase,foot,facing,factor,Color("ffcead") if hit>0 else tint)
