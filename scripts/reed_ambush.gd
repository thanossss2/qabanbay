extends RefCounted
## Chapter I reed ambushes: waves of piglets, boars and tuskers burst out of the
## reeds, the camera locks to the clearing and the trail reopens after the wave.
## Every boar reacts to the hero's spear with hitstun, pushback and launches.

const Cast = preload("res://scripts/cast_motion.gd")
const PixelFlora = preload("res://scripts/pixel_flora.gd")
const HALF_WIDTH := 545.0
const SPAWN_GAP := 0.55
const GRAVITY := 1700.0
## body: hit box at scale 1; scale: sprite size; hp; speed: stalking speed;
## charge: dash speed; windup / recover: seconds; dash: dash duration;
## keep: preferred stalking distance; weight: how far hits push it.
const TYPES := {
 "piglet":{"hp":2,"scale":0.42,"speed":235.0,"charge":470.0,"windup":0.42,"recover":0.55,"dash":0.42,"keep":150.0,"weight":0.65,"alive":3,"tint":Color("e4c4a2")},
 "boar":{"hp":4,"scale":0.62,"speed":175.0,"charge":640.0,"windup":0.62,"recover":0.85,"dash":0.62,"keep":300.0,"weight":1.0,"alive":2,"tint":Color("d9c2a8")},
 "tusker":{"hp":7,"scale":0.86,"speed":150.0,"charge":760.0,"windup":0.85,"recover":1.15,"dash":0.80,"keep":360.0,"weight":1.7,"alive":2,"tint":Color("c9b29a")},
}
const MAX_ALIVE := 3
## Reed thickets stand at both edges of every clearing; boars wait inside.
const THICKET_INSET := 55.0
const THICKET_WIDTH := 230.0
const RUSTLE_LEAD := 0.5
const BODY := Vector2(158.0, 107.0) * 1.21

var game: Node2D
var ambushes: Array[Dictionary] = []
var boars: Array[Dictionary] = []
var current := -1
var cleared := 0

func setup(owner_game: Node2D) -> void:
 game = owner_game

func reset(specs: Array) -> void:
 ambushes.clear()
 boars.clear()
 current = -1
 cleared = 0
 var sorted := specs.duplicate()
 sorted.sort_custom(func(a, b): return a.at < b.at)
 for spec in sorted:
  var wave: Array[String] = []
  for entry in str(spec.get("wave", "")).split(",", false):
   if TYPES.has(entry.strip_edges()):
    wave.append(entry.strip_edges())
  if wave.is_empty():
   for i in range(int(spec.get("count", 2))):
    wave.append("piglet" if i % 2 == 0 else "boar")
  var zone := _zone(float(spec.at))
  ambushes.append({"home":float(spec.at), "zone":zone, "wave":wave, "state":"idle", "sent":0, "next":0.0, "side":1.0, "rustle":[0.0, 0.0], "thickets":[zone.x + THICKET_INSET, zone.y - THICKET_INSET]})

## Resume after a retry: finished clearings stay finished, the open one restarts.
func restart_open() -> void:
 boars.clear()
 current = -1
 for a in ambushes:
  if a.state == "active":
   a.state = "idle"
   a.sent = 0

func _zone(x: float) -> Vector2:
 var zone := Vector2(x - HALF_WIDTH, x + HALF_WIDTH)
 for gap in game.route_gaps:
  if gap.y < x:
   zone.x = maxf(zone.x, gap.y + 120.0)
  elif gap.x > x:
   zone.y = minf(zone.y, gap.x - 120.0)
 return zone

func lock() -> Vector2:
 return ambushes[current].zone if current >= 0 else Vector2.ZERO

func active() -> bool:
 return current >= 0

func alive_count() -> int:
 return boars.filter(func(b): return b.hp > 0).size()

func step(dt: float) -> void:
 if current < 0:
  for i in range(ambushes.size()):
   var a: Dictionary = ambushes[i]
   if a.state == "idle" and game.hero.x >= a.zone.x + 230.0 and game.hero.x <= a.zone.y and game.grounded:
    _open(i)
    break
 for amb in ambushes:
  amb.rustle[0] = maxf(0.0, amb.rustle[0] - dt * 1.4)
  amb.rustle[1] = maxf(0.0, amb.rustle[1] - dt * 1.4)
 if current >= 0:
  var a: Dictionary = ambushes[current]
  a.next -= dt
  if a.sent < a.wave.size() and a.next < RUSTLE_LEAD:
   # The reeds thrash on the side the next boar will burst from.
   var coming: int = 1 if (1.0 if a.sent == 0 else a.side) > 0.0 else 0
   a.rustle[coming] = 1.0
  if a.sent < a.wave.size() and a.next <= 0.0 and alive_count() < MAX_ALIVE:
   _spawn(a)
  if a.sent >= a.wave.size() and alive_count() == 0:
   _close(a)
 for b in boars:
  _step_boar(b, dt)
  if game.phase == game.Phase.LOST:
   return
 _separate()
 for b in boars:
  _solid_against_hero(b, b.x)
 for i in range(boars.size() - 1, -1, -1):
  if boars[i].hp <= 0 and boars[i].down > 1.6:
   boars.remove_at(i)

func _open(index: int) -> void:
 current = index
 var a: Dictionary = ambushes[index]
 a.state = "active"
 a.sent = 0
 a.next = 0.35
 a.side = 1.0
 game._notice("Засада в камышах!" if index == 0 else ["Камыш шевелится!", "Ещё кабаны!", "Секач ведёт стадо!", "Последняя засада перед табуном!"][mini(index - 1, 3)])
 game.audio.play("enemy")
 game.shake = maxf(game.shake, 6.0)

func _close(a: Dictionary) -> void:
 a.state = "done"
 current = -1
 cleared += 1
 game._notice("Путь свободен")
 game.audio.play("unlock")
 if game.hero.x > game.checkpoint_x:
  game.checkpoint = true
  game.checkpoint_x = game.hero.x
  game.checkpoint_y = game._floor_at(game.hero.x)

func _spawn(a: Dictionary) -> void:
 var kind: String = a.wave[a.sent]
 var spec: Dictionary = TYPES[kind]
 # Alternate the reed bank they burst from, starting ahead of the hero.
 var side: float = a.side
 if a.sent == 0:
  side = 1.0
 var x: float = a.thickets[1] + 20.0 if side > 0 else a.thickets[0] - 20.0
 var floor_y: float = _floor(x)
 a.rustle[1 if side > 0 else 0] = 1.0
 boars.append({"kind":kind, "x":x, "y":floor_y, "vx":-side * maxf(260.0, spec.speed * 1.9), "vy":0.0, "hp":int(spec.hp), "max":int(spec.hp), "state":"enter", "timer":0.0, "facing":-side, "stride":0.0, "hit":0.0, "shiver":0.0, "down":0.0, "cool":0.4 + 0.25 * a.sent, "id":randi(), "age":0.0})
 a.sent += 1
 a.side = -side
 a.next = SPAWN_GAP
 game.audio.play("bird" if kind == "piglet" else "enemy")
 for i in range(10):
  game.particles.append({"p":Vector2(x - side * 30.0, floor_y - 40 - i * 12), "v":Vector2(-side * (60 + i * 18), -140 - i * 22), "life":0.7, "color":Color("8fa65a") if i % 2 else Color("c9b46a")})

func _spec(b: Dictionary) -> Dictionary:
 return TYPES[b.kind]

func body(b: Dictionary) -> Rect2:
 var s: float = _spec(b).scale
 var size := Vector2(BODY.x * s * 0.78, BODY.y * s * 0.88)
 return Rect2(b.x - size.x * 0.5, b.y - size.y, size.x, size.y)

func _floor(x: float) -> float:
 var f: float = game._floor_at(x)
 return f if f < 10000.0 else game.FLOOR_Y

func _clamp_x(b: Dictionary) -> void:
 var zone: Vector2 = ambushes[current].zone if current >= 0 else Vector2(b.x - 600, b.x + 600)
 b.x = clampf(b.x, zone.x + 10.0, zone.y - 10.0)

func _step_boar(b: Dictionary, dt: float) -> void:
 var spec := _spec(b)
 b.age += dt
 b.hit = maxf(0.0, b.hit - dt)
 b.shiver = maxf(0.0, b.shiver - dt)
 b.cool = maxf(0.0, b.cool - dt)
 var old_x: float = b.x
 if b.hp <= 0 and b.state != "air":
  b.down += dt
  b.vx = move_toward(b.vx, 0.0, dt * 900.0)
  b.x += b.vx * dt
  b.y = _floor(b.x)
  return
 var dx: float = game.hero.x - b.x
 match b.state:
  "enter":
   b.x += b.vx * dt
   b.y = _floor(b.x)
   b.facing = signf(b.vx)
   if b.age >= 0.55:
    b.state = "stalk"
    b.vx = 0.0
    b.timer = 0.0
  "air":
   b.vy += GRAVITY * dt
   b.x += b.vx * dt
   b.y += b.vy * dt
   _clamp_x(b)
   var ground := _floor(b.x)
   if b.vy > 0.0 and b.y >= ground:
    b.y = ground
    b.vy = 0.0
    if b.state == "air":
     game.shake = maxf(game.shake, 4.0 * spec.weight)
     _dust(b, 7)
     game.audio.play("land")
     b.state = "down" if b.hp > 0 else "dead"
     b.timer = 0.55
     b.vx *= 0.35
    else:
     b.state = "stalk"
     b.vx = 0.0
  "stalk":
   b.facing = 1.0 if dx >= 0.0 else -1.0
   var keep: float = spec.keep
   var gap := absf(dx)
   if gap > keep + 20.0:
    b.x += b.facing * spec.speed * dt
   elif gap < keep - 60.0 and b.kind != "piglet":
    b.x -= b.facing * spec.speed * 0.6 * dt
   if b.cool <= 0.0 and gap < keep + 140.0:
    b.state = "windup"
    b.timer = spec.windup
    b.dir = b.facing
  "windup":
   b.facing = b.dir
   b.shiver = 0.05
   if b.timer <= 0.0:
    b.state = "charge"
    b.timer = spec.dash
    b.passed = false
    b.vy = -300.0 if b.kind == "piglet" else 0.0
    game.audio.play("charge")
  "charge":
   b.x += b.dir * spec.charge * dt
   if b.kind == "piglet":
    b.vy += GRAVITY * dt
    b.y = minf(_floor(b.x), b.y + b.vy * dt)
   else:
    b.y = _floor(b.x)
    if fmod(b.age, 0.09) < dt:
     game.particles.append({"p":Vector2(b.x - b.dir * 30, b.y - 4), "v":Vector2(-b.dir * 60, -40), "life":0.3, "color":Color("c2a178"), "dust":true})
   var before: float = b.x
   _clamp_x(b)
   if b.timer <= 0.0 or not is_equal_approx(before, b.x):
    b.state = "recover"
    b.timer = spec.recover
    b.y = _floor(b.x)
  "recover":
   b.y = _floor(b.x)
   if b.timer <= 0.0:
    b.state = "stalk"
    b.cool = 0.5 + 0.35 * fposmod(float(b.id), 3.0)
  "stun":
   b.x += b.vx * dt
   b.vx = move_toward(b.vx, 0.0, dt * 1500.0)
   _clamp_x(b)
   b.y = _floor(b.x)
   if b.timer <= 0.0:
    b.state = "stalk"
    b.cool = 0.35
  "down":
   b.x += b.vx * dt
   b.vx = move_toward(b.vx, 0.0, dt * 900.0)
   _clamp_x(b)
   b.y = _floor(b.x)
   if b.timer <= 0.0:
    b.state = "stalk"
    b.cool = 0.6
 b.timer -= dt
 b.stride = fposmod(b.stride + absf(b.x - old_x) * 12.0 / (150.0 * spec.scale + 40.0), 12.0)
 _solid_against_hero(b, old_x)

## Boars are solid: they never slide through a hero standing on the ground.
## Only a hero whose feet clear the boar's back passes over it.
func _solid_against_hero(b: Dictionary, old_x: float) -> void:
 if b.hp <= 0 or b.state in ["enter", "air"]:
  return
 if game.hero.y <= clearance_top(b):
  return
 var spec := _spec(b)
 var reach: float = body(b).size.x * 0.5 + game.HERO_HALF_WIDTH
 var gap: float = b.x - game.hero.x
 if absf(gap) >= reach:
  return
 var side: float = signf(old_x - game.hero.x)
 if side == 0.0:
  side = -b.facing
 if b.state == "charge" and signf(b.dir) == -side:
  if game.invulnerable <= 0.0:
   game.hurt_from_x = b.x
   game._hurt()
  b.state = "recover"
  b.timer = spec.recover * 0.7
  b.vy = 0.0
 b.x = game.hero.x + side * reach
 b.y = _floor(b.x)

## Feet above this line pass over the boar.
func clearance_top(b: Dictionary) -> float:
 return b.y - body(b).size.y * 0.62

func blockers() -> Array:
 var result := []
 for b in boars:
  if b.hp > 0 and b.state not in ["enter", "air"]:
   var box := body(b)
   result.append({"l":box.position.x, "r":box.end.x, "top":clearance_top(b)})
 return result

func _dust(b: Dictionary, count: int) -> void:
 for i in range(count):
  game.particles.append({"p":Vector2(b.x + (i - count * 0.5) * 12, b.y - 3), "v":Vector2((i - count * 0.5) * 30, -60 - i * 9), "life":0.4, "color":Color("c2a178"), "dust":true})

func _separate() -> void:
 for i in range(boars.size()):
  for j in range(i + 1, boars.size()):
   var a: Dictionary = boars[i]
   var c: Dictionary = boars[j]
   if a.hp <= 0 or c.hp <= 0 or a.state == "charge" or c.state == "charge":
    continue
   var need := (body(a).size.x + body(c).size.x) * 0.32
   var d: float = c.x - a.x
   if absf(d) < need:
    var push := (need - absf(d)) * 0.5 * (1.0 if d >= 0.0 else -1.0)
    a.x -= push
    c.x += push

## A spear swing. Returns how many boars it struck this frame.
func strike(weapon: Rect2, damage: int, push: float, stun: float, launch: bool, hits: Dictionary) -> int:
 var count := 0
 for b in boars:
  var key := "reed_%d" % b.id
  if b.hp <= 0 or hits.has(key) or b.state == "enter":
   continue
  if not weapon.intersects(body(b)):
   continue
  hits[key] = true
  count += 1
  var spec := _spec(b)
  b.hp = maxi(0, b.hp - damage)
  b.hit = 0.16
  b.shiver = 0.22
  var away: float = signf(b.x - game.hero.x)
  if away == 0.0:
   away = game.facing
  var weight: float = spec.weight
  if b.kind == "tusker" and b.state == "charge" and not launch and b.hp > 0:
   # A charging tusker shrugs off light pokes; break its charge with the finisher.
   continue
  if launch or b.hp <= 0:
   b.state = "air"
   b.vx = away * push / weight
   b.vy = -(520.0 if launch else 300.0) / sqrt(weight)
   b.y -= 2.0
  else:
   b.state = "stun"
   b.timer = stun
   b.vx = away * push / weight
  b.facing = -away
 return count

func draw(canvas: CanvasItem, camera_x: float, clock: float) -> void:
 _draw_thickets(canvas, camera_x, clock, false)
 _draw_boars(canvas, camera_x, clock)
 _draw_thickets(canvas, camera_x, clock, true)

const REED_GREENS := [Color("3f5f2c"), Color("55783a"), Color("6f9146"), Color("8aa452"), Color("a9b064"), Color("b9a865")]

## Tall pixel-art reed beds. The back layer sits behind the boars and the front
## layer in front of them, so a boar is seen pushing out through the stems.
func _draw_thickets(canvas: CanvasItem, camera_x: float, clock: float, front: bool) -> void:
 var view_w: float = canvas.get_viewport_rect().size.x
 var margin: float = game._view_margin()
 for a in ambushes:
  for side in range(2):
   var cx: float = a.thickets[side] - camera_x
   if cx < -THICKET_WIDTH - margin or cx > view_w + THICKET_WIDTH + margin:
    continue
   var rustle: float = a.rustle[side]
   var ground: float = _floor(a.thickets[side])
   var count := 46 if front else 40
   if not front:
    # Dark mass of old stems at the base of the bed.
    var mass := PackedVector2Array()
    for k in range(13):
     var u := float(k) / 12.0
     var rise := 70.0 * sin(PI * u) + 8.0 * absf(sin(u * 19.0 + a.home)) * sin(PI * u)
     mass.append(Vector2(cx - THICKET_WIDTH * 0.55 + THICKET_WIDTH * 1.1 * u, ground + 2.0 - rise))
    mass.append(Vector2(cx + THICKET_WIDTH * 0.55, ground + 6.0))
    mass.append(Vector2(cx - THICKET_WIDTH * 0.55, ground + 6.0))
    canvas.draw_colored_polygon(mass, Color("2f4522"))
    # Texture the mass: crossing old straws, dry broken stems, leaf litter.
    for k in range(70):
     var seed := int(a.home) * 3 + side * 71 + k * 53
     var u := float(seed % 89) / 88.0
     var bx := roundf(cx - THICKET_WIDTH * 0.5 + THICKET_WIDTH * u)
     var tall := (20.0 + float((seed / 5) % 50)) * sin(PI * clampf(u * 1.05, 0.0, 1.0)) + 6.0
     var tilt := float(seed % 11 - 5) * 1.6
     var tone: Color = [Color("243a1b"), Color("3a5428"), Color("5d5a33"), Color("7d6f45")][(seed / 3) % 4]
     canvas.draw_line(Vector2(bx, ground + 4.0), Vector2(roundf(bx + tilt), roundf(ground + 4.0 - tall)), tone, 1.0)
     if k % 4 == 0:
      canvas.draw_rect(Rect2(bx + tilt, ground + 3.0 - tall, 1, 1), Color("a99a68"))
    for k in range(24):
     var seed := int(a.home) * 5 + side * 31 + k * 97
     var lx := roundf(cx - THICKET_WIDTH * 0.55 + THICKET_WIDTH * 1.1 * float(seed % 101) / 100.0)
     canvas.draw_rect(Rect2(lx, ground + 2.0 + float(seed % 3), 3, 1), [Color("6b5a35"), Color("8b7a4c"), Color("4d4a2a")][seed % 3])
   for i in range(count):
    var seed := int(a.home) * 7 + side * 131 + i * 37 + (0 if front else 999)
    var u := float(seed % 97) / 96.0
    var spread := THICKET_WIDTH * (0.92 if front else 1.05)
    var bx := cx - spread * 0.5 + spread * u
    var height := 120.0 + float((seed / 7) % 90) + (0.0 if front else 25.0)
    var phase := float(seed % 13) * 0.7
    var sway := sin(clock * 1.7 + phase) * 4.0 + rustle * sin(clock * 24.0 + phase) * 11.0
    PixelFlora.reed_sprite(canvas, Vector2(bx, ground + 4.0), height, sway, seed, 0.0 if front else 0.28)

func _draw_boars(canvas: CanvasItem, camera_x: float, clock: float) -> void:
 for b in boars:
  var p := Vector2(b.x - camera_x, b.y)
  if p.x < -250 or p.x > canvas.get_viewport_rect().size.x + 250:
   continue
  var spec := _spec(b)
  var s: float = spec.scale
  var fade := 1.0 - smoothstep(0.9, 1.6, b.down) if b.hp <= 0 else 1.0
  _shadow(canvas, Vector2(p.x, _floor(b.x)), 60.0 * s, fade)
  var row := 0
  var col := int(clock * 9.0) % 12
  var angle := 0.0
  match b.state:
   "stalk":
    row = 1 if absf(b.x - game.hero.x) > spec.keep + 20.0 else 0
    col = int(b.stride) % 12
   "windup":
    row = 2
    col = clampi(int((1.0 - b.timer / spec.windup) * 5.0), 0, 4)
   "charge":
    row = 2
    col = 6 + int(b.stride) % 6
   "recover":
    row = 0
    col = int(clock * 5.0) % 12
   "stun":
    row = 3
    col = 1 if b.shiver > 0.0 else 2
   "enter":
    row = 1
    col = int(b.stride) % 12
   "air":
    row = 3
    col = 2
    angle = clampf(b.vy / 900.0, -0.5, 0.5) * -b.facing
   "down", "dead":
    row = 3
    col = 11 if b.hp <= 0 else 8
  if b.hp <= 0 and b.state != "air":
   row = 3
   col = mini(11, 6 + int(b.down * 14.0))
  if b.shiver > 0.0:
   p.x += 3.0 * (1.0 if int(b.shiver * 60.0) % 2 == 0 else -1.0)
  var tint: Color = spec.tint
  if b.hit > 0.08:
   tint = Color(2.4, 2.2, 2.0)
  elif b.state == "windup" and int(clock * 14.0) % 2 == 0:
   tint = Color(1.5, 1.05, 0.9)
  tint.a = fade
  Cast.paint(canvas, "boar", row, col * 0.5 + 0.01, p, b.facing, 1.21 * s, tint, angle)
  if b.state == "windup":
   var top := p + Vector2(0, -BODY.y * s - 18)
   canvas.draw_line(top + Vector2(0, -16), top, Color("ffdc77"), 5)
   canvas.draw_circle(top + Vector2(0, 8), 3, Color("ffdc77"))
  if b.hp > 0 and b.hp < b.max:
   var w := 46.0 * maxf(0.7, s * 1.3)
   var at := p + Vector2(-w * 0.5, -BODY.y * s - 10)
   canvas.draw_rect(Rect2(at, Vector2(w, 5)), Color(0.08, 0.06, 0.04, 0.8))
   canvas.draw_rect(Rect2(at + Vector2(1, 1), Vector2((w - 2) * float(b.hp) / float(b.max), 3)), Color("e8b04f"))

func _shadow(canvas: CanvasItem, p: Vector2, width: float, alpha: float) -> void:
 var points := PackedVector2Array()
 for i in range(16):
  var a := TAU * i / 16
  points.append(p + Vector2(cos(a) * width, sin(a) * 6 + 3))
 canvas.draw_colored_polygon(points, Color(0.03, 0.05, 0.03, 0.24 * alpha))
