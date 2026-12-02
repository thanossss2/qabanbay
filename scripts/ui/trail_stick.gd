extends Control

const RADIUS := 57.0
var owner_id := -1
var displacement := Vector2.ZERO

func release() -> void:
 owner_id = -1
 displacement = Vector2.ZERO
 queue_redraw()

func track(index: int, point: Vector2, pressed: bool, starting: bool) -> bool:
 var offset := point - get_global_rect().get_center()
 if starting and owner_id == -1 and offset.length() <= size.x * 0.52:
  owner_id = index
 if owner_id != index: return false
 if pressed:
  displacement = (offset / RADIUS).limit_length(1.0)
  queue_redraw()
 else:
  release()
 return true

func _draw() -> void:
 var p := size * 0.5
 draw_circle(p,74,Color("171b22aa"))
 draw_arc(p,71,0,TAU,64,Color("d5c19ebd"),2,true)
 for side in [-1,1]:
  var tip := p + Vector2(side*56,0)
  draw_polyline(PackedVector2Array([tip+Vector2(-side*8,-7),tip,tip+Vector2(-side*8,7)]),Color("eddbb2ad"),3,true)
 var thumb := p + displacement*43
 draw_circle(thumb+Vector2(0,3),26,Color("10242ecb"))
 draw_circle(thumb,25,Color("406965ee") if owner_id!=-1 else Color("375356e0"))
 draw_arc(thumb,24,0,TAU,48,Color("f2d393"),2,true)
 draw_colored_polygon(PackedVector2Array([thumb+Vector2(0,-6),thumb+Vector2(6,0),thumb+Vector2(0,6),thumb+Vector2(-6,0)]),Color("ddc99b"))
