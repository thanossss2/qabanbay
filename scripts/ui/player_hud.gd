extends Control

const IVORY := Color("f3e3bf")
const BRONZE := Color("f2c25b")
const INK := Color("141a20ec")
var face: Texture2D
var age := 1
var mirrored := false
var fighter := ""
var health := 6
var maximum := 6
var trail := 1.0
var last_ratio := 1.0

func setup(chapter: int, enemy := false) -> void:
 age = chapter
 mirrored = enemy
 var kk: bool = preload("res://scripts/kazakh.gd").enabled
 fighter = (("ҚАБАН" if kk else "КАБАН") if age == 1 else "АРСЛАН") if enemy else ("ЕРАСЫЛ" if age == 1 else ("ҚАБАНБАЙ" if kk else "КАБАНБАЙ"))
 if not enemy:
  face = load("res://art/animation/batyr-portraits.png")
 texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 queue_redraw()

func update_status(value: int, limit: int) -> void:
 if value==health and limit==maximum: return
 health=value
 maximum=maxi(limit,1)
 last_ratio=clampf(float(health)/maximum,0.0,1.0)
 trail=maxf(trail,last_ratio)
 queue_redraw()

func _process(delta: float) -> void:
 if trail>last_ratio:
  trail=move_toward(trail,last_ratio,delta*0.6)
  queue_redraw()

func _draw() -> void:
 var start := 61.0 if not mirrored else 6.0
 var length := size.x-71.0
 var bar := Vector2(start,16)
 var end := bar+Vector2(length,0)
 draw_rect(Rect2(bar+Vector2(0,2),Vector2(length,13)),INK)
 draw_line(bar,end,BRONZE,2)
 draw_line(bar+Vector2(0,14),end+Vector2(0,14),Color("937d58"),1)
 for pair in [[trail,Color("a64b3f")],[last_ratio,IVORY]]:
  var width: float = floorf((length-4)*float(pair[0]))
  var x := end.x-2-width if mirrored else start+2
  if width>0:
   draw_rect(Rect2(x,19,width,8),pair[1])
 for i in range(1,7):
  var x:=roundf(start+length*i/7.0)
  draw_line(Vector2(x,19),Vector2(x,27),Color("534c4480"),1)
 var fin:=bar if mirrored else end
 var side:=1 if mirrored else -1
 draw_colored_polygon(PackedVector2Array([fin+Vector2(side*22,15),fin+Vector2(0,15),fin+Vector2(side*6,21),fin+Vector2(side*25,21)]),BRONZE)
 var align:=HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT
 var font: Font = preload("res://scripts/ui/pixel_ui.gd").font()
 draw_string(font,Vector2(start,52)+Vector2(0,2),fighter,align,length,16,Color("1a1210"))
 draw_string(font,Vector2(start,52),fighter,align,length,16,IVORY)
 if not mirrored and face:
  var cell:=face.get_width()/3.0
  var i:=0 if age==1 else 1 if age<=3 else 2
  draw_rect(Rect2(0,4,55,55),INK)
  draw_texture_rect_region(face,Rect2(2,6,51,51),Rect2(i*cell,0,cell,face.get_height()))
  draw_rect(Rect2(0,4,55,55),BRONZE,false,2)
 elif mirrored:
  var p:=Vector2(size.x-32,25)
  draw_colored_polygon(PackedVector2Array([p-Vector2(0,17),p+Vector2(17,0),p+Vector2(0,17),p-Vector2(17,0)]),INK)
  draw_polyline(PackedVector2Array([p-Vector2(0,15),p+Vector2(15,0),p+Vector2(0,15),p-Vector2(15,0),p-Vector2(0,15)]),BRONZE,2)
  draw_polyline(PackedVector2Array([p+Vector2(-7,-5),p+Vector2(0,7),p+Vector2(7,-5)]),IVORY,3)

