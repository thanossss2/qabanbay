extends SceneTree
const Cast=preload("res://scripts/cast_motion.gd")

func _initialize()->void:
 var poses:=0
 var sizes:Array[float]=[]
 for actor in ["youth","adult","veteran","elder","infantry","archer","boar","herd","lance","mounted-bow","standing","mounted-saber","fallen","breakthrough","saddled","elder-walk","duelist","kumys-drink","mount-weight"]:
  var im:=Cast.sheet(actor).get_image()
  assert(im.get_width()==Cast.SIZE*12)
  var idle_min:=1000
  var idle_max:=0
  for row in range(im.get_height()/Cast.SIZE):
   for column in range(12):
    var cell:=im.get_region(Rect2i(column*Cast.SIZE,row*Cast.SIZE,Cast.SIZE,Cast.SIZE))
    var bounds:=cell.get_used_rect()
    assert(bounds.has_area(),"%s row %d frame %d is empty"%[actor,row,column])
    if column%2==0:
     assert(bounds.end.y==int(Cast.SOLE.y),"%s key pose is off the ground"%actor)
    if row==0 and column%2==0:
     idle_min=mini(idle_min,bounds.size.y)
     idle_max=maxi(idle_max,bounds.size.y)
    if actor=="standing" or (actor=="mounted-saber" and row==1) or (actor=="duelist" and row>=4) or (actor=="kumys-drink" and row==3):
     var hooves:=Rect2i(0,145,Cast.SIZE,Cast.SIZE-145)
     var reference:=im.get_region(Rect2i(0,row*Cast.SIZE+145,Cast.SIZE,Cast.SIZE-145))
     var actual:=cell.get_region(hooves)
     for y in range(actual.get_height()):
      for x in range(actual.get_width()):
       var pixel:=actual.get_pixel(x,y)
       var ref:=reference.get_pixel(x,y)
       assert(pixel.a==ref.a and (pixel.a==0 or pixel==ref),"Standing horse moved its feet")
    if actor=="elder" and row==2 and column>=6:
     assert(cell.get_pixel(144,102).a==0,"Extra palm returned below the raised staff")
    var braced:bool=actor in ["youth","adult","veteran"] and row in [3,5] or actor in ["archer","infantry"] and row in [2,3]
    if braced:
     var boots:=Rect2i(0,159,Cast.SIZE,33)
     var first:=im.get_region(Rect2i(0,row*Cast.SIZE+159,Cast.SIZE,33))
     assert(cell.get_region(boots).get_data()==first.get_data(),"Grounded strike moved the boots: "+actor)
    poses+=1
  if actor in ["youth","adult","veteran"]:
   assert(idle_max-idle_min<16,"Idle silhouette changes height: "+actor)
   sizes.append((idle_max+idle_min)*.5*Cast.HERO_SCALE[[0,1,3][sizes.size()]])
 assert(sizes[0]<sizes[1] and sizes[1]<sizes[2])
 var finish:=Cast.sheet("spear-finish").get_image()
 assert(finish.get_width()==288*12 and finish.get_height()==192)
 for column in range(12):
  assert(finish.get_region(Rect2i(column*288,0,288,192)).get_used_rect().end.x>235)
 print("Cast checked: ",poses," exposures; grounded keys, stable hooves, repaired elder and three hero ages ",sizes)
 quit()

