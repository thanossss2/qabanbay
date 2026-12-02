extends Control

var chapter_title := ""
var chapter_index := 0
const ART := preload("res://art/animation/chapter-covers.png")
const PLACES := ["ЗАЙСАН   /   КӨЛ ЖАҒАСЫ","АЯГОЗ   /   КОННЫЙ ДОЗОР","АЯГОЗ   /   ПОЕДИНОК","АЯГОЗ   /   ПЕШИЙ СТРОЙ","УЩЕЛЬЕ   /   АРЬЕРГАРД"]
var tip := ""
var ratio := 0.0
var clock := 0.0

func _process(delta: float) -> void:
 clock += delta
 queue_redraw()

func _draw() -> void:
 var viewport := get_viewport_rect().size
 draw_rect(Rect2(Vector2.ZERO, viewport), Color("#102b34"))
 var scale_factor := minf(viewport.x / 1280.0, viewport.y / 720.0)
 draw_set_transform((viewport - Vector2(1280, 720) * scale_factor) * 0.5, 0.0, Vector2.ONE * scale_factor)
 texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
 var cell:=ART.get_size()/Vector2(3,2)
 var zoom:=1.0+0.025*smoothstep(0.0,2.5,clock)
 var extent:=Vector2(cell.x,minf(cell.y,cell.x*720.0/1280.0))/zoom
 var origin:=Vector2(chapter_index%3,floori(chapter_index/3.0))*cell+(cell-extent)*0.5
 draw_texture_rect_region(ART,Rect2(-8,0,1296,720),Rect2(origin,extent))
 for row in range(64):
  draw_rect(Rect2(0,row*12,1280,12),Color(0.035,0.067,0.09,0.12+0.82*smoothstep(16.0,46.0,row)))
 var font := ThemeDB.fallback_font
 draw_string(font,Vector2(68,452),("I ТАРАУ" if chapter_index == 0 else "ГЛАВА "+["I","II","III","IV","V"][chapter_index])+"     ◆     "+PLACES[chapter_index],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("efc986"))
 draw_string(font,Vector2(64,520),chapter_title,HORIZONTAL_ALIGNMENT_LEFT,1130,50,Color("fff0d2"))
 var bar := Rect2(69,565,1142,4)
 draw_rect(bar, Color("#081c23"))
 if ratio < 0.0:
  var travel := (sin(clock * 3.0) * 0.5 + 0.5) * (bar.size.x-95.0)
  draw_rect(Rect2(bar.position + Vector2(travel, 0), Vector2(95, bar.size.y)), Color("#71c5c1"))
 else:
  var fill:=bar.size.x*clampf(ratio,0,1)
  draw_rect(Rect2(bar.position, Vector2(fill, bar.size.y)), Color("#71c5c1"))
  if fill>4:
   draw_rect(Rect2(bar.position+Vector2(fill-4,-2),Vector2(4,8)), Color("ffe0a1"))
 for i in range(5):
  var p:=Vector2(70+i*285,567)
  draw_colored_polygon(PackedVector2Array([p+Vector2(0,-5),p+Vector2(5,0),p+Vector2(0,5),p+Vector2(-5,0)]),Color("f0ca82") if i<=chapter_index else Color("6b807e"))
 draw_string(font,Vector2(68,629),tip,HORIZONTAL_ALIGNMENT_LEFT,1142,22,Color("#dbebe4"))
 for offset in [Vector2(32,32),Vector2(1248,32),Vector2(32,688),Vector2(1248,688)]:
  var inward:=Vector2(1 if offset.x<640 else -1,1 if offset.y<360 else -1)
  var points:=PackedVector2Array()
  for knot in [Vector2(0,33),Vector2(0,10),Vector2(10,10),Vector2(10,0),Vector2(33,0)]:
   points.append(offset+knot*inward)
  draw_polyline(points,Color("e6c68b"),2)
 draw_set_transform(Vector2.ZERO)
