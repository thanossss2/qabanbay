extends RefCounted
## Staged chapter II cutscenes: the blessing at the aul at dawn, Zhanibek
## riding up, and the scouts falling back from the Ayagoz in the evening.
## Same stage rules as story_scene.gd: each dialogue line restarts its beat.

const Cast = preload("res://scripts/cast_motion.gd")
const FLOOR_Y := 550.0
const STAGE_LIFT := 70.0
const RIDER_SCALE := 1.24
const ELDER_SCALE := 0.86
const GALLOP := 330.0

var art = preload("res://scripts/level_art.gd").new()

func _init() -> void:
 art.landscape_chapter = 2

static func soft(t: float) -> float:
 return smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0))

func draw(node: Node2D, outro: bool, line: int, t: float, clock: float, kazakh: bool) -> void:
 var lift := Vector2(0, -STAGE_LIFT)
 var shot := _outro(t, clock, kazakh) if outro else _intro(line, t, clock, kazakh)
 var cam: float = shot.cam
 node.draw_set_transform(lift)
 art.background(node, cam, Vector2(1280, 720), 2, 40000.0)
 art.ground(node, cam, 1280.0, FLOOR_Y)
 for prop in shot.get("props", []):
  node.draw_set_transform(Vector2.ZERO)
  art.prop(node, prop[0], Vector2(prop[1] - cam, FLOOR_Y - STAGE_LIFT), prop[2])
 node.draw_set_transform(lift)
 for actor in shot.actors:
  _actor(node, actor, cam)
 node.draw_set_transform(lift)
 for dust in shot.get("dust", []):
  node.draw_rect(Rect2(dust - Vector2(cam, 0), Vector2(6, 6)), Color(0.80, 0.68, 0.48, 0.5))
 node.draw_set_transform(Vector2.ZERO)
 var tint: Color = shot.get("tint", Color(0, 0, 0, 0))
 if tint.a > 0.0:
  node.draw_rect(Rect2(0, 0, 1280, 720), tint)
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

## actor: {kind, x, row, phase, facing, scale, tint?}
func _actor(node: Node2D, a: Dictionary, cam: float) -> void:
 var foot := Vector2(float(a.x) - cam, FLOOR_Y - STAGE_LIFT)
 if foot.x < -260 or foot.x > 1540:
  return
 var scale: float = a.get("scale", 1.0)
 var width := 30.0 * scale if a.kind == "elder" else 62.0 * scale
 var shadow := PackedVector2Array()
 for i in range(16):
  var ang := TAU * i / 16
  shadow.append(foot + Vector2(cos(ang) * width, sin(ang) * 5 + 3))
 node.draw_colored_polygon(shadow, Color(0.03, 0.05, 0.03, 0.25))
 Cast.paint(node, a.kind, int(a.row), float(a.phase), foot, float(a.facing), scale, a.get("tint", Color.WHITE))

## Mounted rider: riding when moving, otherwise the standing row.
func _rider(kind: String, x: float, moving: bool, facing: float, clock: float, tint := Color.WHITE) -> Dictionary:
 return {"kind":kind, "x":x, "row":0 if moving else 4, "phase":fposmod(clock * 15.0, 6.0) if moving else 0.0, "facing":facing, "scale":RIDER_SCALE if kind != "guard-ride" else 1.12, "tint":tint}

func _elder(x: float, row: int, t: float, facing: float) -> Dictionary:
 return {"kind":"elder", "x":x, "row":row, "phase":fposmod(t * 4.0, 6.0), "facing":facing, "scale":ELDER_SCALE}

func _dust(x: float, facing: float, clock: float) -> Array:
 var puffs := []
 for k in range(4):
  puffs.append(Vector2(x - facing * (70.0 + k * 16.0), FLOOR_Y - 6.0 - fposmod(clock * 46.0 + k * 11.0, 22.0)))
 return puffs

func _aul() -> Array:
 return [["yurt", 260.0, Vector2(300, 230)], ["yurt", -120.0, Vector2(250, 190)], ["tree", 1250.0, Vector2(200, 200)]]

func _intro(line: int, t: float, clock: float, kazakh: bool) -> Dictionary:
 var hero_x := 760.0
 if line == 0:
  # Dawn at the aul: the elder raises his palms over the saddled riders.
  var cam := lerpf(420.0, 140.0, soft(t / 5.0))
  var elder_row := 2 if t > 1.2 else 1
  var actors := [_elder(560.0, elder_row, t, 1.0), _rider("batyr-ride", hero_x, false, -1.0, clock)]
  var title := "Ауыл · таң сәрі" if kazakh else "Аул · рассвет"
  return {"cam":cam, "actors":actors, "props":_aul(), "bars":t / 0.8, "fade":1.0 - soft(t / 0.9), "tint":Color(1.0, 0.70, 0.40, 0.18 * (1.0 - soft(t / 6.0))), "title":title, "title_alpha":soft((t - 0.6) / 0.8) * (1.0 - soft((t - 4.0) / 0.8))}
 # Zhanibek gallops in from the steppe, reins in beside Kabanbay, and after
 # a word both riders set off east together.
 var arrive := soft(t / 2.0)
 var zhan_x := lerpf(1500.0, hero_x + 190.0, arrive)
 var go := maxf(0.0, t - 4.5)
 var run := go * GALLOP
 var moving := go > 0.0
 var actors := [_elder(560.0, 0, t, 1.0)]
 var hero_face := 1.0 if t > 1.0 else -1.0
 actors.append(_rider("batyr-ride", hero_x + run, moving, hero_face, clock))
 actors.append(_rider("duelist", zhan_x + run, arrive < 0.99 or moving, -1.0 if not moving else 1.0, clock))
 var dust := []
 if arrive < 0.99:
  dust += _dust(zhan_x, -1.0, clock)
 if moving:
  dust += _dust(hero_x + run, 1.0, clock) + _dust(zhan_x + run, 1.0, clock)
 var cam := lerpf(140.0, 320.0, soft(t / 2.0)) + run * soft(go / 1.2)
 return {"cam":cam, "actors":actors, "props":_aul(), "dust":dust}

func _outro(t: float, clock: float, kazakh: bool) -> Dictionary:
 # Evening on the Ayagoz field: the last scouts ride off east while
 # Kabanbay and Zhanibek rein in on the rise and look towards the armies.
 var arrive := soft(t / 2.4)
 var hero_x := lerpf(-120.0, 560.0, arrive)
 var zhan_x := hero_x - 170.0
 var actors := [_rider("duelist", zhan_x, arrive < 0.99, 1.0, clock), _rider("batyr-ride", hero_x, arrive < 0.99, 1.0, clock)]
 var dust := []
 for i in range(3):
  var sx := 900.0 + i * 150.0 + t * 260.0
  actors.append(_rider("guard-ride", sx, true, 1.0, clock + i * 0.13, Color("d9b8a8")))
  dust += _dust(sx, 1.0, clock + i)
 if arrive < 0.99:
  dust += _dust(hero_x, 1.0, clock)
 var title := "Аягөз даласы" if kazakh else "Поле у Аягоза"
 return {"cam":lerpf(0.0, 260.0, soft(t / 5.0)), "actors":actors, "props":[["tree", 120.0, Vector2(200, 200)]], "dust":dust, "bars":t / 0.8, "fade":1.0 - soft(t / 0.8), "tint":Color(0.95, 0.45, 0.2, 0.22 * soft(t / 2.5)), "title":title, "title_alpha":soft((t - 1.2) / 1.0)}
