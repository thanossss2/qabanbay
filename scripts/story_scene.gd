extends RefCounted
## Staged chapter I cutscenes drawn with the game's own art: a moving camera
## over the Zaysan shore, letterbox bars, and actors that act out each line
## of the intro and outro dialogue. Each line restarts its own beat timer.

const Cast = preload("res://scripts/cast_motion.gd")
const YURT_X := 390.0
const FLOOR_Y := 550.0
## The stage is lifted so the subtitle strip sits under the actors' feet.
const STAGE_LIFT := 70.0
const HERO_SCALE := 0.79
const ELDER_SCALE := 0.80
const HERD_SCALE := 1.21

var art = preload("res://scripts/level_art.gd").new()

func _init() -> void:
 art.landscape_chapter = 1

static func soft(t: float) -> float:
 return smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))

## outro: false for the intro. line: dialogue index. t: seconds into the line.
func draw(node: Node2D, outro: bool, line: int, t: float, clock: float) -> void:
 # The game resets its zoom before cutscenes; lift the whole stage.
 var lift := Vector2(0, -STAGE_LIFT)
 node.draw_set_transform(lift)
 var shot := _outro(line, t, clock) if outro else _intro(line, t, clock)
 var cam: float = shot.cam
 art.background(node, cam, Vector2(1280, 720), 1, 13650.0)
 art.ground(node, cam, 1280.0, FLOOR_Y)
 node.draw_set_transform(lift)
 for prop in shot.get("props", []):
  # Swaying sprites set their own transform, so props take the lift in
  # their coordinates instead.
  node.draw_set_transform(Vector2.ZERO)
  art.prop(node, prop[0], Vector2(prop[1] - cam, FLOOR_Y - STAGE_LIFT), prop[2])
 node.draw_set_transform(lift)
 # Firewood stacked by the yurt.
 for i in range(int(shot.get("logs", 5))):
  var lx := 470.0 - cam + (i % 3) * 20.0 + (i / 3) * 10.0
  var ly := FLOOR_Y - 8.0 - (i / 3) * 8.0
  node.draw_rect(Rect2(lx, ly, 24, 8), Color("6b4a2e"))
  node.draw_rect(Rect2(lx, ly + 1, 22, 2), Color("9a7148"))
  node.draw_rect(Rect2(lx + 20, ly + 1, 4, 6), Color("d9b98a"))
 for actor in shot.actors:
  _actor(node, actor, cam)
 node.draw_set_transform(lift)
 for dust in shot.get("dust", []):
  node.draw_rect(Rect2(dust - Vector2(cam, 0), Vector2(5, 5)), Color(0.78, 0.66, 0.46, 0.55))
 node.draw_set_transform(Vector2.ZERO)
 var tint: Color = shot.get("tint", Color(0, 0, 0, 0))
 if tint.a > 0.0:
  node.draw_rect(Rect2(0, 0, 1280, 720), tint)
 # Letterbox bars slide in at the start of a scene.
 var bar: float = 64.0 * soft(shot.get("bars", 1.0))
 node.draw_rect(Rect2(0, 0, 1280, bar), Color("05090a"))
 node.draw_rect(Rect2(0, 720 - bar, 1280, bar), Color("05090a"))
 var title: String = shot.get("title", "")
 if title != "":
  var alpha: float = shot.get("title_alpha", 1.0)
  var font: Font = preload("res://scripts/ui/pixel_ui.gd").font()
  var size := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32)
  var x := roundf(640 - size.x * 0.5)
  node.draw_string(font, Vector2(x, 184), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.1, 0.07, 0.06, alpha * 0.8))
  node.draw_string(font, Vector2(x, 180), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.95, 0.76, 0.36, alpha))
 var fade: float = shot.get("fade", 0.0)
 if fade > 0.0:
  node.draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, fade))
 node.draw_set_transform(Vector2.ZERO)

## actor: {kind, x, row, phase, facing, scale?, tint?, y?}
func _actor(node: Node2D, a: Dictionary, cam: float) -> void:
 var foot := Vector2(float(a.x) - cam, float(a.get("y", FLOOR_Y)) - STAGE_LIFT)
 if foot.x < -200 or foot.x > 1480:
  return
 var scale: float = a.get("scale", 1.0)
 var shadow := PackedVector2Array()
 var width := 30.0 * scale if a.kind != "herd" else 60.0
 for i in range(16):
  var ang := TAU * i / 16
  shadow.append(Vector2(foot.x, FLOOR_Y - STAGE_LIFT) + Vector2(cos(ang) * width, sin(ang) * 5 + 3))
 node.draw_colored_polygon(shadow, Color(0.03, 0.05, 0.03, 0.25))
 Cast.paint(node, a.kind, int(a.row), float(a.phase), foot, float(a.facing), scale, a.get("tint", Color.WHITE))

func _hero(x: float, row: int, phase: float, facing: float) -> Dictionary:
 return {"kind":"youth", "x":x, "row":row, "phase":phase, "facing":facing, "scale":HERO_SCALE}

func _elder(x: float, row: int, phase: float, facing: float) -> Dictionary:
 return {"kind":"elder", "x":x, "row":row, "phase":phase, "facing":facing, "scale":ELDER_SCALE}

func _horse(x: float, row: int, phase: float, facing: float) -> Dictionary:
 return {"kind":"herd", "x":x, "row":row, "phase":phase, "facing":facing, "scale":HERD_SCALE}

## Walking/running pose: phase follows the distance covered so feet don't skate.
static func stride(distance: float, cycle: float) -> float:
 return fposmod(distance / cycle * 6.0, 6.0)

func _shore_props() -> Array:
 return [["yurt", YURT_X, Vector2(300, 230)], ["tree", -40.0, Vector2(190, 190)], ["reeds", 900.0, Vector2(110, 110)], ["tree", 1180.0, Vector2(210, 210)], ["reeds", 1500.0, Vector2(120, 110)], ["teresken", 760.0, Vector2(30, 30)]]

func _intro(line: int, t: float, clock: float) -> Dictionary:
 var idle := 5.0 * (0.5 - 0.5 * cos(clock * 2.8))
 match line:
  0:
   # Dawn over Zaysan: the camera drifts from the lake to the yurt, where
   # Erasyl stacks the last logs.
   var cam := lerpf(520.0, 40.0, soft(t / 5.5))
   var actors := [_hero(560.0, 0, idle, -1.0)]
   var props := _shore_props()
   return {"cam":cam, "actors":actors, "props":props, "logs":clampi(int(t / 1.1) + 1, 1, 5), "bars":t / 0.8, "tint":Color(1.0, 0.72, 0.4, 0.16 * (1.0 - soft(t / 6.0))), "fade":1.0 - soft(t / 0.9), "title":"Зайсан · XVIII ғасырдың басы", "title_alpha":soft((t - 0.6) / 0.8) * (1.0 - soft((t - 4.2) / 0.8))}
  1:
   # The shepherd runs in from the pasture, waving his staff.
   var arrive := soft(t / 2.2)
   var start := 1240.0
   var x := lerpf(start, 720.0, arrive)
   var elder_row := 3 if arrive < 0.99 else 2
   var elder_phase := stride(start - x, 48.0) if arrive < 0.99 else fposmod(t * 6.0, 6.0)
   var hero_face := 1.0 if t > 0.9 else -1.0
   return {"cam":40.0 + 60.0 * soft(t / 2.0), "actors":[_hero(560.0, 0, idle, hero_face), _elder(x, elder_row, elder_phase, -1.0)], "props":_shore_props()}
  _:
   # Erasyl sets off along the trail; the shepherd heads back to the aul.
   var go := maxf(0.0, t - 0.6)
   var hero_x := 560.0 + go * 230.0
   var hero_row := 1 if go > 0.0 else 0
   var hero_phase := stride(hero_x - 560.0, 114.0) if go > 0.0 else idle
   var elder_x := 720.0 - maxf(0.0, t - 1.2) * 60.0
   var elder_phase := stride(720.0 - elder_x, 48.0)
   var cam := lerpf(100.0, hero_x - 520.0, soft(go / 1.5)) if go > 0.0 else 100.0
   return {"cam":cam, "actors":[_elder(elder_x, 3 if t > 1.2 else 1, elder_phase if t > 1.2 else fposmod(t * 6.0, 6.0), -1.0 if t > 1.2 else -1.0), _hero(hero_x, hero_row, hero_phase, 1.0)], "props":_shore_props(), "fade":soft((t - 4.2) / 0.8)}

func _outro(line: int, t: float, clock: float) -> Dictionary:
 var idle := 5.0 * (0.5 - 0.5 * cos(clock * 2.8))
 var herd_home := 920.0
 match line:
  0:
   # The herd gallops back past Erasyl to the pasture by the lake.
   var run := t * 380.0
   var actors := [_hero(780.0, 0, idle, 1.0)]
   var dust := []
   for i in range(3):
    var x := maxf(herd_home + i * 170.0, 1500.0 + i * 200.0 - run)
    var settled := x <= herd_home + i * 170.0 + 1.0
    actors.append(_horse(x, 0 if settled else 1, fposmod(clock * 5.0, 6.0) if settled else stride(run, 160.0), -1.0))
    if not settled:
     for k in range(3):
      dust.append(Vector2(x + 50.0 + k * 14.0, FLOOR_Y - 4.0 - fposmod(clock * 40.0 + k * 9.0, 18.0)))
   return {"cam":lerpf(420.0, 60.0, soft(t / 3.5)), "actors":actors, "props":_shore_props(), "dust":dust, "bars":t / 0.8, "fade":1.0 - soft(t / 0.8)}
  1:
   # The shepherd walks up to Erasyl and thanks him.
   var walk := soft(t / 2.4)
   var x := lerpf(80.0, 690.0, walk)
   var talking := walk >= 0.99
   var actors := [_horse(herd_home, 0, fposmod(clock * 4.0, 6.0), 1.0), _horse(herd_home + 170.0, 0, fposmod(clock * 4.0 + 2.0, 6.0), -1.0), _horse(herd_home + 340.0, 0, fposmod(clock * 4.0 + 4.0, 6.0), 1.0)]
   actors.append(_elder(x, 1 if talking else 3, fposmod(t * 6.0, 6.0) if talking else stride(x - 80.0, 48.0), 1.0))
   actors.append(_hero(780.0, 0, idle, -1.0))
   return {"cam":lerpf(60.0, 220.0, soft(t / 3.0)), "actors":actors, "props":_shore_props()}
  _:
   # Evening: Erasyl walks off along the shore; the road to Ayagoz begins.
   var hero_x := 780.0 + t * 120.0
   var actors := [_horse(herd_home, 0, fposmod(clock * 4.0, 6.0), 1.0), _horse(herd_home + 170.0, 0, fposmod(clock * 4.0 + 2.0, 6.0), -1.0), _elder(690.0, 2, fposmod(t * 4.0, 6.0), 1.0), _hero(hero_x, 1, stride(hero_x - 780.0, 114.0), 1.0)]
   return {"cam":lerpf(220.0, 560.0, soft(t / 5.0)), "actors":actors, "props":_shore_props(), "tint":Color(0.95, 0.45, 0.2, 0.22 * soft(t / 2.5)), "title":"Батыр жолы басталады", "title_alpha":soft((t - 1.6) / 1.0)}
