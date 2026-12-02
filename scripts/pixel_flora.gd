@tool
extends RefCounted
## Chapter I scenery drawn in code to sit with the painted Zaysan backdrop.
## Static parts (trunks, willow crowns, stones, clay mesas, bushes) are painted
## once per pixel into a cached texture: noise-based leaf and bark texture,
## faceted stone, wavy clay strata, top-left light and ordered dithering.
## Parts that move in the wind (willow strands, grass, reeds, twigs, umbels) are
## painted at 1 px into sprites too and drawn sheared by the wind, so each
## plant costs one draw call. Shapes are seeded from the prop's name and size so they
## stay stable while the camera moves.

const NAMES := ["tree", "dead_tree", "poplar", "rock", "grass_tuft", "reeds", "saxaul", "calligonum", "teresken", "anabasis", "ferula", "clay_rock", "clay_mound"]
const LEAF := [Color("1d3318"), Color("2a4421"), Color("3a5a2a"), Color("4f7236"), Color("678a42"), Color("86a452"), Color("b0c672")]
const BARK := [Color("2c2018"), Color("45321f"), Color("634630"), Color("846446"), Color("a8865e")]
const STONE := [Color("37342c"), Color("534e42"), Color("6f695a"), Color("8d8571"), Color("aba38b"), Color("cbc4ab")]
const SAX := [Color("332e28"), Color("4f483f"), Color("6c6458"), Color("8c8476"), Color("aca596")]
const WOOL := [Color("5f6152"), Color("7c7e69"), Color("9a9a82"), Color("b7b69c"), Color("d3d1b8"), Color("e9e6d2")]
const GRASS := [Color("55602a"), Color("6d7a34"), Color("8a9a48"), Color("a7b04f"), Color("c2b86a"), Color("dccb90")]
const CLAY := [Color("efe3cc"), Color("e0bf93"), Color("d58a55"), Color("b85a34"), Color("ead6b2"), Color("cc7442"), Color("a3472c")]
const OUTLINE := Color("1c2116")
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const LIGHT := Vector2(-0.55, -0.83)

static var _baked := {}
static var _noises := {}
## While true, wind is zero: used when baking swaying plants into sprites.
static var _still := false

## Paints CanvasItem-style draw calls into an Image, so the same plant code
## can be baked once and then drawn as a single swaying sprite.
class ImageCanvas:
 var img: Image
 func _init(w: int, h: int) -> void:
  img = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
 func _plot(x: int, y: int, c: Color) -> void:
  if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
   if c.a >= 0.999:
    img.set_pixel(x, y, c)
   else:
    img.set_pixel(x, y, img.get_pixel(x, y).blend(c))
 func draw_rect(r: Rect2, c: Color, _filled := true, _width := -1.0, _aa := false) -> void:
  for y in range(int(roundf(r.position.y)), int(roundf(r.position.y + r.size.y))):
   for x in range(int(roundf(r.position.x)), int(roundf(r.position.x + r.size.x))):
    _plot(x, y, c)
 func draw_line(a: Vector2, b: Vector2, c: Color, width := 1.0, _aa := false) -> void:
  var w := maxi(1, int(roundf(width)))
  var lo := -((w - 1) / 2)
  var d := b - a
  var steps := maxi(1, int(ceilf(maxf(absf(d.x), absf(d.y)))))
  var upright := absf(d.y) >= absf(d.x)
  for s in range(steps + 1):
   var p := a.lerp(b, float(s) / steps)
   var x := int(floorf(p.x))
   var y := int(floorf(p.y))
   for k in range(lo, lo + w):
    if upright:
     _plot(x + k, y, c)
    else:
     _plot(x, y + k, c)
 func draw_circle(p: Vector2, r: float, c: Color, _filled := true, _width := -1.0, _aa := false) -> void:
  for y in range(int(floorf(p.y - r)), int(ceilf(p.y + r)) + 1):
   for x in range(int(floorf(p.x - r)), int(ceilf(p.x + r)) + 1):
    if Vector2(x + 0.5, y + 0.5).distance_squared_to(p) <= r * r:
     _plot(x, y, c)

static func _wind(x: float) -> float:
 return 0.0 if _still else sin(x)

## Bakes a plant drawn by painter(canvas, foot) into a cropped sprite whose
## origin is the foot. height is the sprite's reach above the foot.
static func _bake_live(w: int, h: int, painter: Callable) -> Dictionary:
 var canvas := ImageCanvas.new(w, h)
 var foot := Vector2(w / 2, h - 16)
 _still = true
 painter.call(canvas, foot)
 _still = false
 var used := canvas.img.get_used_rect()
 if used.size.x <= 0:
  used = Rect2i(0, 0, 1, 1)
 var img := canvas.img.get_region(used)
 return {"tex": ImageTexture.create_from_image(img), "origin": foot - Vector2(used.position), "height": maxf(8.0, foot.y - used.position.y)}

## Draws a baked sprite leaning in the wind: a shear about the anchor row, so
## the far end moves by sway pixels while the anchor stays put. Optional
## vertical stretch lets one sprite serve several heights.
static func _sway_blit(node: CanvasItem, entry: Dictionary, at: Vector2, sway: float, stretch := 1.0, anchor_y := 0.0, reach := 0.0) -> void:
 var span: float = reach if reach != 0.0 else -float(entry.height)
 var k := sway / span
 node.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(k, stretch), (at + Vector2(0, anchor_y)).round()))
 node.draw_texture(entry.tex, -entry.origin - Vector2(0, anchor_y / stretch))
 node.draw_set_transform_matrix(Transform2D.IDENTITY)

static func handles(name: String) -> bool:
 return name in NAMES

static func _seed(name: String, size: Vector2) -> int:
 return absi(hash(name) ^ (int(size.x) * 73856093) ^ (int(size.y) * 19349663))

static func _rand(seed: int, i: int) -> float:
 return float(absi(hash(seed * 31 + i * 7919)) % 10000) / 10000.0

## 0: smooth simplex, 1: leaf cells (distance), 2: facets (cell value).
static func _noise(kind: int) -> FastNoiseLite:
 if _noises.has(kind):
  return _noises[kind]
 var n := FastNoiseLite.new()
 match kind:
  0:
   n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
   n.frequency = 0.08
  1:
   n.noise_type = FastNoiseLite.TYPE_CELLULAR
   n.frequency = 0.24
   n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
  2:
   n.noise_type = FastNoiseLite.TYPE_CELLULAR
   n.frequency = 0.075
   n.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
 _noises[kind] = n
 return n

## Ordered dither of a continuous palette level.
static func _pick(palette: Array, level: float, x: int, y: int) -> Color:
 var threshold: float = (float(BAYER[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0
 return palette[clampi(int(floorf(level + threshold - 0.5)), 0, palette.size() - 1)]

static func _put(img: Image, x: int, y: int, c: Color) -> void:
 if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
  if c.a >= 0.999:
   img.set_pixel(x, y, c)
  else:
   img.set_pixel(x, y, img.get_pixel(x, y).blend(c))

static func _finish(img: Image, origin: Vector2) -> Dictionary:
 return {"tex": ImageTexture.create_from_image(img), "origin": origin}

## Crisp 1 px rectangle drawn live.
static func _px(node, x: float, y: float, w: float, h: float, color: Color) -> void:
 node.draw_rect(Rect2(roundf(x), roundf(y), maxf(1.0, roundf(w)), maxf(1.0, roundf(h))), color)

static func _dot(node, p: Vector2, r: float, color: Color) -> void:
 if r < 1.2:
  node.draw_rect(Rect2(p.round(), Vector2.ONE * maxf(1.0, roundf(r * 2.0))), color)
 else:
  node.draw_circle(p.round(), r, color)

static func _line(node, a: Vector2, b: Vector2, color: Color, width: float) -> void:
 node.draw_line(a.round(), b.round(), color, maxf(1.0, roundf(width)))

static func _shadow(node: CanvasItem, at: Vector2, half: float) -> void:
 var points := PackedVector2Array()
 for i in range(20):
  var a := TAU * i / 20
  points.append(at + Vector2(cos(a) * half, sin(a) * 4 + 3))
 node.draw_colored_polygon(points, Color(0.04, 0.06, 0.02, 0.3))

## Bump when any baked art changes so old disk caches are ignored.
const CACHE_VERSION := "f4"
## Pre-baked chapter I sprites shipped with the game (tools/bake_flora.gd).
const BUNDLE_DIR := "res://art/flora_baked"
## Where new bakes are saved; the bake tool points it at BUNDLE_DIR.
static var cache_dir := "user://flora_cache"
static var _index: ConfigFile
static var _bundle: ConfigFile

## Baked sprites come from the shipped bundle, then the disk cache; anything
## missing is painted once and saved, so only a first launch ever paints.
static func _cached(key: String, maker: Callable) -> Dictionary:
 if _baked.has(key):
  return _baked[key]
 if _bundle == null:
  _bundle = ConfigFile.new()
  _bundle.load(BUNDLE_DIR.path_join("index.cfg"))
 if cache_dir != BUNDLE_DIR and _bundle.has_section_key(CACHE_VERSION, key):
  var shipped: Variant = load(BUNDLE_DIR.path_join("%s_%s.png" % [CACHE_VERSION, key]))
  if shipped is Texture2D:
   var info: Array = _bundle.get_value(CACHE_VERSION, key)
   _baked[key] = {"tex": shipped, "origin": info[0], "height": info[1]}
   return _baked[key]
 if _index == null:
  _index = ConfigFile.new()
  _index.load(cache_dir.path_join("index.cfg"))
 var path := cache_dir.path_join("%s_%s.png" % [CACHE_VERSION, key])
 var meta: Variant = _index.get_value(CACHE_VERSION, key) if _index.has_section_key(CACHE_VERSION, key) else null
 if meta is Array and FileAccess.file_exists(path):
  var img := Image.load_from_file(path)
  if img != null and not img.is_empty():
   _baked[key] = {"tex": ImageTexture.create_from_image(img), "origin": meta[0], "height": meta[1]}
   return _baked[key]
 var entry: Dictionary = maker.call()
 _baked[key] = entry
 DirAccess.make_dir_recursive_absolute(cache_dir)
 if entry.tex.get_image().save_png(path) == OK:
  _index.set_value(CACHE_VERSION, key, [entry.origin, float(entry.get("height", 0.0))])
  _index.save(cache_dir.path_join("index.cfg"))
 return entry

static func _blit(node: CanvasItem, entry: Dictionary, at: Vector2) -> void:
 node.draw_texture(entry.tex, (at - entry.origin).round())

static func draw(node: CanvasItem, name: String, at: Vector2, size: Vector2, tint: Color, time: float) -> void:
 var seed := _seed(name, size)
 at = at.round()
 var wave := sin(time * 1.8 + float(seed % 97) * 0.13)
 match name:
  "tree", "poplar": _willow(node, at, size, seed, time, false)
  "dead_tree": _willow(node, at, size, seed, time, true)
  "rock":
   _shadow(node, at, size.x * 0.42)
   _blit(node, _cached("rock%d" % seed, _bake_rock.bind(seed, size)), at)
  "saxaul": _saxaul(node, at, size, seed, time)
  "teresken": _blit(node, _cached("teresken%d" % seed, _bake_teresken.bind(seed, size)), at)
  "clay_rock", "clay_mound":
   _shadow(node, at, size.x * 0.85)
   _blit(node, _cached("clay%d" % seed, _bake_clay.bind(seed, size)), at)
  "grass_tuft", "reeds", "calligonum", "anabasis", "ferula":
   var amp: float = {"grass_tuft": 3.0, "reeds": 4.0, "calligonum": 1.5, "anabasis": 1.5, "ferula": 5.0}[name]
   _sway_blit(node, _plant(name, seed, size), at, wave * amp)

static func _plant(name: String, seed: int, size: Vector2) -> Dictionary:
 var painter: Callable
 match name:
  "grass_tuft": painter = func(c, foot): _tuft(c, foot, size, seed, 0.0)
  "reeds": painter = func(c, foot): _reeds(c, foot, size, seed, 0.0)
  "calligonum": painter = func(c, foot): _calligonum(c, foot, size, seed, 0.0)
  "anabasis": painter = func(c, foot): _anabasis(c, foot, size, seed, 0.0)
  _: painter = func(c, foot): _ferula(c, foot, size, seed, 0.0)
 return _cached("%s%d" % [name, seed], _bake_live.bind(int(size.x * 2.6) + 80, int(size.y * 1.8) + 90, painter))

## Ambush and shore reed stems share a small set of baked variants; each stem
## is one sprite stretched to its height and sheared by the wind.
const REED_VARIANTS := 9
const REED_BUCKETS := [140.0, 180.0, 220.0]

static func _reed_variant(v: int, bucket: float, dim: float) -> Dictionary:
 return _cached("reed%d_%d_%d" % [v, int(bucket), int(dim * 100.0)], _bake_live.bind(90, int(bucket) + 70, func(c, foot): reed_stem(c, foot, bucket, 0.0, v * 7 + 3, dim, 0.0)))

static func reed_sprite(node: CanvasItem, base: Vector2, height: float, sway: float, seed: int, dim: float) -> void:
 var bucket: float = REED_BUCKETS[0]
 for b in REED_BUCKETS:
  if absf(b - height) < absf(bucket - height):
   bucket = b
 var entry := _reed_variant(absi(seed) % REED_VARIANTS, bucket, dim)
 var stretch := height / bucket
 _sway_blit(node, entry, base, sway, stretch)

## Bakes every chapter I prop up front so nothing is painted mid-run.
static func prewarm(props: Array) -> void:
 for v in range(REED_VARIANTS):
  for bucket in REED_BUCKETS:
   for dim in [0.0, 0.28]:
    _reed_variant(v, bucket, dim)
 for p in props:
  var name: String = p[0]
  var size: Vector2 = p[1]
  var seed := _seed(name, size)
  match name:
   "tree", "poplar", "dead_tree":
    _cached("willow%d%s" % [seed, name == "dead_tree"], _bake_willow.bind(seed, size, name == "dead_tree"))
    if name != "dead_tree":
     _strands(seed, size)
   "rock": _cached("rock%d" % seed, _bake_rock.bind(seed, size))
   "teresken": _cached("teresken%d" % seed, _bake_teresken.bind(seed, size))
   "saxaul":
    _cached("saxaul%d" % seed, _bake_saxaul.bind(seed, size))
    _twigs(seed, size)
   "clay_rock", "clay_mound": _cached("clay%d" % seed, _bake_clay.bind(seed, size))
   "grass_tuft", "reeds", "calligonum", "anabasis", "ferula": _plant(name, seed, size)

# --- Willow ---------------------------------------------------------------

static func _willow_shape(seed: int, size: Vector2) -> Dictionary:
 var h := maxf(size.x, size.y) * 1.05
 var w := h * 0.95
 var lean := (_rand(seed, 1) - 0.5) * 0.12 * h
 var trunk_h := h * 0.48
 var top := Vector2(lean, -trunk_h)
 var c := top + Vector2(0, -h * 0.12)
 var limbs: Array = []
 for k in range(5):
  var side := -1.0 if k % 2 == 0 else 1.0
  var start := top + Vector2(0, trunk_h * 0.08 * k / 5.0)
  var end := start + Vector2(side * w * (0.12 + 0.26 * _rand(seed, 40 + k)), -h * (0.12 + 0.14 * _rand(seed, 50 + k)))
  limbs.append([start, end, side * 4.0])
 return {"h": h, "w": w, "lean": lean, "trunk_h": trunk_h, "top": top, "c": c, "rx": w * 0.47, "ry": h * 0.28, "limbs": limbs}

## Stamps a shaded round limb along a gently bent path.
static func _paint_limb(img: Image, o: Vector2, from: Vector2, to: Vector2, bend: float, w0: float, w1: float, palette: Array, seed: int) -> void:
 var normal := (to - from).orthogonal().normalized()
 var length := from.distance_to(to)
 var steps := maxi(2, int(length / 1.2))
 var grain := _noise(0)
 for s in range(steps + 1):
  var t := float(s) / steps
  var p := from.lerp(to, t) + normal * sin(t * PI) * bend + o
  var r := maxf(0.6, lerpf(w0, w1, t) * 0.5)
  for yy in range(int(floorf(p.y - r)), int(ceilf(p.y + r)) + 1):
   for xx in range(int(floorf(p.x - r)), int(ceilf(p.x + r)) + 1):
    var q := (Vector2(xx, yy) - p) / r
    if q.length_squared() > 1.0:
     continue
    var light := 0.55 + q.dot(LIGHT) * 0.45 + grain.get_noise_2d(xx * 2.0 + (seed % 997), yy * 2.0) * 0.25
    _put(img, xx, yy, _pick(palette, 0.6 + light * (palette.size() - 1.6), xx, yy))

static func _bake_willow(seed: int, size: Vector2, bare: bool) -> Dictionary:
 var g := _willow_shape(seed, size)
 var h: float = g.h
 var w: float = g.w
 var W := int(w * 1.12) + 12
 var H := int(h * 1.02) + 12
 var o := Vector2(W / 2, H - 6)
 var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
 var grain := _noise(0)
 var leaves := _noise(1)
 var c: Vector2 = g.c
 var rx: float = g.rx
 var ry: float = g.ry
 if not bare:
  # Back curtain: dark still strands behind the trunk.
  for i in range(int(w / 3.0)):
   var u := _rand(seed, 3000 + i) * 2.0 - 1.0
   var x := int(o.x + c.x + u * rx * 0.95)
   var y0 := int(o.y + c.y + ry * 0.2)
   var y1 := int(minf(o.y - 16.0, o.y + c.y + ry * 0.4 + h * 0.2 * _rand(seed, 3100 + i) * (1.0 - absf(u) * 0.4)))
   for y in range(y0, y1):
    _put(img, x + (1 if (y + i) % 6 < 2 else 0), y, LEAF[1] if (y + i) % 3 else LEAF[2])
 # Trunk: a shaded cylinder with flared roots and vertical bark furrows.
 var trunk_h: float = g.trunk_h
 var lean: float = g.lean
 for r in range(int(trunk_h) + 6):
  var t := float(r) / trunk_h
  var cx := lerpf(0.0, lean, t) + sin(t * 5.0 + seed) * 3.0
  var half := lerpf(w * 0.055, w * 0.03, minf(t, 1.0)) + w * 0.07 * pow(maxf(0.0, 1.0 - t), 7.0)
  var y := int(o.y) - r
  for xx in range(int(floorf(o.x + cx - half - 1.0)), int(ceilf(o.x + cx + half + 1.0)) + 1):
   var u := (xx - o.x - cx) / half
   if absf(u) > 1.0 + 1.0 / half:
    continue
   if absf(u) > 1.0:
    _put(img, xx, y, OUTLINE)
    continue
   var furrow := grain.get_noise_2d(xx * 1.4 + (seed % 997), y * 0.16)
   var light := 0.62 - u * 0.42 - sqrt(maxf(0.0, u * u)) * 0.12
   if furrow > 0.3:
    light -= 0.45
   elif furrow > 0.18:
    light += 0.12
   _put(img, xx, y, _pick(BARK, light * 4.2, xx, y))
 # Knot hole.
 var knot := o + Vector2(lean * 0.4 + w * 0.012, -trunk_h * 0.45)
 for yy in range(-3, 4):
  for xx in range(-2, 3):
   if xx * xx * 2.2 + yy * yy < 8.0:
    _put(img, int(knot.x) + xx, int(knot.y) + yy, BARK[0] if yy > -2 else BARK[3])
 for limb in g.limbs:
  _paint_limb(img, o, limb[0], limb[1], limb[2], w * 0.045, 2.0, BARK, seed)
 if bare:
  for limb in g.limbs:
   var tip: Vector2 = limb[1]
   var side: float = signf(float(limb[2]))
   for f in range(3):
    var a := -PI * 0.5 + side * (0.3 + 0.35 * f) + (_rand(seed, 60 + f) - 0.5) * 0.4
    _paint_limb(img, o, tip, tip + Vector2(cos(a), sin(a)) * w * 0.09, 1.0, 2.0, 1.0, BARK, seed)
  return _finish(img, o)
 # Crown: overlapping leaf clumps; each pixel belongs to its nearest clump
 # and is lit from that clump's top-left, with leaf-sized cells on top.
 var clumps: Array[Vector3] = []
 for i in range(int(rx * ry / 42.0)):
  var a := TAU * _rand(seed, 100 + i)
  var d := sqrt(_rand(seed, 300 + i))
  clumps.append(Vector3(c.x + cos(a) * rx * d * 0.86, c.y + sin(a) * ry * d * 0.78, 6.0 + 7.0 * _rand(seed, 500 + i) * (1.15 - d * 0.5)))
 var best := PackedFloat32Array()
 best.resize(W * H)
 best.fill(9.0)
 var owner := PackedInt32Array()
 owner.resize(W * H)
 owner.fill(-1)
 # Edge wobble sampled once per pixel of the crown box.
 var x0 := maxi(0, int(o.x + c.x - rx - 24.0))
 var x1 := mini(W, int(o.x + c.x + rx + 24.0))
 var y0 := maxi(0, int(o.y + c.y - ry - 24.0))
 var y1 := mini(H, int(o.y + c.y + ry + 24.0))
 var wobble := PackedFloat32Array()
 wobble.resize(W * H)
 for yy in range(y0, y1):
  for xx in range(x0, x1):
   wobble[yy * W + xx] = grain.get_noise_2d(xx * 3.2 + (seed % 997), yy * 3.2) * 0.22
 for i in range(clumps.size()):
  var k: Vector3 = clumps[i]
  for yy in range(int(o.y + k.y - k.z - 3.0), int(o.y + k.y + k.z + 3.0)):
   for xx in range(int(o.x + k.x - k.z - 3.0), int(o.x + k.x + k.z + 3.0)):
    if xx < x0 or yy < y0 or xx >= x1 or yy >= y1:
     continue
    var idx := yy * W + xx
    # Lower clumps sit in front of the ones above them.
    var d := Vector2(xx - o.x - k.x, yy - o.y - k.y).length() / k.z + wobble[idx] - (k.y - c.y) / ry * 0.08
    if d < 1.0 and d < best[idx]:
     best[idx] = d
     owner[idx] = i
 for yy in range(y0, y1):
  for xx in range(x0, x1):
   var idx := yy * W + xx
   var i := owner[idx]
   if i < 0:
    continue
   var k: Vector3 = clumps[i]
   var q := Vector2(xx - o.x - k.x, yy - o.y - k.y) / k.z
   var d: float = best[idx]
   var cell := leaves.get_noise_2d(xx + (seed % 997) * 0.37, yy)
   # Ragged edge: leaf cells fall away near the rim.
   if d > 0.82 and cell > 0.1:
    continue
   var local := q.dot(LIGHT)
   var crown := -((xx - o.x - c.x) / rx * 0.45 + (yy - o.y - c.y) / ry * 0.6)
   var level := 2.7 + local * 1.0 + crown * 1.1 - cell * 1.9
   if d > 0.9 and local < 0.0:
    level -= 0.8
   var col := _pick(LEAF, level, xx, yy)
   # Single sunlit leaves and dark pockets between them.
   if cell < -0.62 and local > -0.1 and (xx + yy) % 2 == 0:
    col = LEAF[mini(6, int(level) + 2)]
   elif cell > 0.5 and d < 0.8:
    col = LEAF[maxi(0, int(level) - 2)]
   _put(img, xx, yy, col)
 return _finish(img, o)

static func _strands(seed: int, size: Vector2) -> Dictionary:
 var g := _willow_shape(seed, size)
 return _cached("strands%d" % seed, _bake_live.bind(int(g.w * 1.3) + 40, int(g.h * 1.1) + 40, func(c, foot): _willow_strands(c, foot, size, seed, 0.0)))

static func _willow(node: CanvasItem, at: Vector2, size: Vector2, seed: int, time: float, bare: bool) -> void:
 var g := _willow_shape(seed, size)
 _shadow(node, at, float(g.w) * 0.3)
 _blit(node, _cached("willow%d%s" % [seed, bare], _bake_willow.bind(seed, size, bare)), at)
 if bare:
  return
 # The curtain hangs from the crown and swings below it.
 var c: Vector2 = g.c
 var anchor := c.y - float(g.ry) * 0.3
 var sway := sin(time * 1.3 + _rand(seed, 2) * 6.0) * 5.0 + sin(time * 2.1 + seed % 11) * 1.5
 _sway_blit(node, _strands(seed, size), at, sway, 1.0, anchor, -anchor - 14.0)

static func _willow_strands(node, at: Vector2, size: Vector2, seed: int, time: float) -> void:
 var g := _willow_shape(seed, size)
 var w: float = g.w
 var h: float = g.h
 # Front curtain: fine strands of tiny leaves swinging in the wind.
 var sway := _wind(time * 1.3 + _rand(seed, 2) * 6.0)
 var c: Vector2 = at + g.c
 var rx: float = g.rx
 var ry: float = g.ry
 for i in range(int(w / 3.0)):
  var u := _rand(seed, 1000 + i) * 2.0 - 1.0
  var x := c.x + u * rx * 0.97
  var top := c.y + ry * (0.1 + 0.45 * sqrt(maxf(0.0, 1.0 - u * u))) - 6.0 - _rand(seed, 1300 + i) * ry * 0.5
  var bottom := minf(at.y - 14.0, c.y + ry * 0.45 + h * 0.24 * _rand(seed, 1400 + i) * (1.0 - absf(u) * 0.45))
  var phase := _rand(seed, 1800 + i) * 6.0
  var lit := (1.0 - u) * 0.5
  var leaves := maxi(2, int((bottom - top) / 3.0))
  for s in range(leaves):
   var t := float(s) / leaves
   var dx := (sway * 5.0 + _wind(time * 2.1 + phase) * 2.0) * t * t + u * 5.0 * t
   var level := clampi(int(2.0 + lit * 2.8 + (1.0 - t) * 0.8 - _rand(seed, 2200 + i * 5 + s % 5) * 1.6), 1, 5)
   var px := x + dx
   var py := top + s * 3.0
   _px(node, px, py, 1, 3, LEAF[level - 1])
   _px(node, px + (-1.0 if s % 2 == 0 else 1.0), py + 1.0, 1, 2, LEAF[level])
   if level >= 4 and s % 4 == 1:
    _px(node, px - 1.0, py + 1.0, 1, 1, LEAF[6])

# --- Rock -----------------------------------------------------------------

static func _bake_rock(seed: int, size: Vector2) -> Dictionary:
 var w := size.x * 0.74
 var h := size.y * 0.72
 var W := int(w) + 10
 var H := int(h) + 12
 var o := Vector2(W / 2, H - 5)
 var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
 var grain := _noise(0)
 var facets := _noise(2)
 var profile := PackedFloat32Array()
 profile.resize(W)
 for xx in range(W):
  var u := (xx - o.x) / (w * 0.5)
  if absf(u) >= 1.0:
   profile[xx] = -99.0
  else:
   profile[xx] = h * pow(1.0 - pow(absf(u), 2.4), 0.55) * (1.0 + 0.12 * grain.get_noise_2d(xx * 1.5 + (seed % 997), 7.0))
 for yy in range(H):
  for xx in range(W):
   var prof: float = profile[xx]
   var up := o.y + 3.0 - yy
   if prof < 0.0 or up < 0.0 or up > prof + 3.0:
    continue
   var u := (xx - o.x) / (w * 0.5)
   var edge := prof + 3.0 - up < 1.0 or (xx > 0 and profile[xx - 1] < 0.0) or (xx < W - 1 and profile[xx + 1] < 0.0)
   if not edge and xx > 0 and xx < W - 1:
    edge = up > profile[xx - 1] + 3.0 or up > profile[xx + 1] + 3.0
   if edge:
    _put(img, xx, yy, OUTLINE)
    continue
   var v := up / (prof + 3.0)
   var facet := facets.get_noise_2d(xx + (seed % 997), yy * 1.3)
   var light := 0.42 - u * 0.32 + v * 0.42 + facet * 0.22 + grain.get_noise_2d(xx * 4.0, yy * 4.0 + (seed % 997)) * 0.08
   if up < 3.0:
    light -= 0.3
   var col := _pick(STONE, light * 5.2, xx, yy)
   # Moss and lichen on the cap.
   var moss := grain.get_noise_2d(xx * 2.6 + (seed % 997), yy * 2.6)
   if v > 0.78 and absf(u) < 0.75 and moss > 0.12:
    col = _pick([Color("3f5326"), Color("5d7434"), Color("7c9746"), Color("a3b866")], 1.2 + light * 2.2 + moss, xx, yy)
   elif absi(hash(xx * 7 + yy * 131 + seed)) % 61 == 0:
    col = Color("c9b77a") if (xx + yy) % 2 else STONE[0]
   _put(img, xx, yy, col)
 # Cracks with a lit lip.
 for k in range(maxi(1, int(w / 24.0))):
  var p := o + Vector2(w * (-0.3 + 0.6 * _rand(seed, 40 + k)), -h * (0.5 + 0.3 * _rand(seed, 50 + k)))
  for j in range(5):
   var q := p + Vector2((_rand(seed, 60 + k * 5 + j) - 0.5) * 5.0, 2.0 + _rand(seed, 70 + k * 5 + j) * 3.0)
   for s in range(6):
    var m := p.lerp(q, s / 6.0)
    if m.x >= 1 and m.y >= 0 and m.x < W - 1 and m.y < H and img.get_pixel(int(m.x), int(m.y)).a > 0.5:
     _put(img, int(m.x), int(m.y), STONE[0])
     _put(img, int(m.x) + 1, int(m.y), Color(1, 1, 0.9, 0.35))
   p = q
 return _finish(img, o)

# --- Clay mesa ------------------------------------------------------------

static func _bake_clay(seed: int, size: Vector2) -> Dictionary:
 var h := size.y * 0.85
 var w := size.x * 1.7
 var W := int(w) + 8
 var H := int(h) + 8
 var o := Vector2(W / 2, H - 4)
 var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
 var grain := _noise(0)
 var band := maxf(5.0, h / 7.0)
 var halves := PackedFloat32Array()
 halves.resize(int(h) + 1)
 for r in range(int(h) + 1):
  var t := r / h
  var terrace := 0.035 if int(r / band) % 2 == 0 else 0.0
  halves[r] = w * 0.5 * minf(1.0, sqrt(maxf(0.0, 1.0 - pow(t, 3.0))) * 1.05) * (1.0 + 0.03 * sin(r * 0.37 + (seed % 997)) - terrace)
 for r in range(int(h) + 1):
  var half: float = halves[r]
  var yy := int(o.y) + 2 - r
  var next_half: float = halves[r + 1] if r < int(h) else 0.0
  for xx in range(int(o.x - half) - 1, int(o.x + half) + 2):
   var lx := xx - o.x
   if absf(lx) > half:
    continue
   var u := lx / maxf(half, 1.0)
   # Silhouette outline: sides and any step exposed above.
   if absf(lx) > half - 1.0 or absf(lx) > next_half:
    _put(img, xx, yy, Color("5a2e1e") if u < 0.0 else Color("4a2418"))
    continue
   var bc := (r + sin(lx * 0.05 + (seed % 997)) * 2.0 + grain.get_noise_2d(lx * 0.6, r * 0.6 + (seed % 997)) * 1.6) / band
   var b := int(floorf(bc))
   var frac := bc - b
   var col: Color = CLAY[absi(b + seed) % CLAY.size()]
   if frac > 0.86:
    col = col.lightened(0.16)
   elif frac < 0.1:
    col = col.darkened(0.16)
   col = col.darkened(maxf(0.0, u) * 0.26)
   if u < -0.85:
    col = col.lightened(0.08)
   # Rain gullies: vertical streaks with a lit edge.
   var gully := grain.get_noise_2d(lx * 1.7 + (seed % 997), r * 0.11)
   if gully > 0.42:
    col = col.darkened(0.2)
   elif gully > 0.33:
    col = col.lightened(0.07)
   var fleck := float(absi(hash(xx * 13 + yy * 977 + seed)) % 100) / 100.0
   if fleck < 0.08:
    col = col.darkened(0.14)
   elif fleck > 0.93:
    col = col.lightened(0.14)
   elif fleck > 0.5 and fleck < 0.53 and frac > 0.3:
    col = col.darkened(0.3)
   _put(img, xx, yy, col)
 # Weathered pale cap.
 var cap: float = halves[int(h)]
 for xx in range(int(o.x - cap * 0.8), int(o.x + cap * 0.6)):
  _put(img, xx, int(o.y) + 2 - int(h), Color("f7efdf"))
 # Pebbles fallen at the foot.
 for k in range(int(w / 9.0)):
  var px := int(o.x - w * 0.55 + w * 1.1 * _rand(seed, 300 + k))
  var r := 1 + int(_rand(seed, 400 + k) * 2.0)
  for yy in range(-r, r + 1):
   for xx in range(-r - 1, r + 2):
    if xx * xx + yy * yy * 2 <= r * r + 1:
     var tone: Color = CLAY[(k + 3) % CLAY.size()].darkened(0.1 + 0.15 * float(yy + r) / (2 * r))
     _put(img, px + xx, int(o.y) + 1 + yy, tone)
 return _finish(img, o)

# --- Teresken ---------------------------------------------------------------

static func _bake_teresken(seed: int, size: Vector2) -> Dictionary:
 var w := size.x * 2.4
 var h := size.y
 var W := int(w) + 8
 var H := int(h) + 8
 var o := Vector2(W / 2, H - 3)
 var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
 var grain := _noise(0)
 var wool := _noise(1)
 for k in range(6):
  var x := o.x + (k - 2.5) * w * 0.07
  for yy in range(int(h * 0.45)):
   _put(img, int(x + (k - 2.5) * yy * 0.06), int(o.y) - yy, Color("6e5d48"))
 for yy in range(H):
  for xx in range(W):
   var dx := (xx - o.x) / (w * 0.5)
   var dy := (o.y - yy) / h
   if dy < -0.05:
    continue
   var cell := wool.get_noise_2d(xx * 1.3 + (seed % 997), yy * 1.3)
   var d := dx * dx + dy * dy + grain.get_noise_2d(xx * 3.0, yy * 3.0 + (seed % 997)) * 0.18
   if d > 1.0 or (d > 0.8 and cell > 0.0):
    continue
   var light := 0.22 - dx * 0.32 + dy * 0.5 - cell * 0.85
   if d > 0.88:
    light -= 0.3
   var col := _pick(WOOL, light * 5.4, xx, yy)
   if cell > 0.55 and d < 0.7:
    col = Color("6e5d48")
   elif cell < -0.6 and light > 0.4:
    col = WOOL[5]
   _put(img, xx, yy, col)
 return _finish(img, o)

# --- Saxaul -----------------------------------------------------------------

static func _saxaul_shape(seed: int, size: Vector2) -> Dictionary:
 var scale := size.y / 120.0
 var segs: Array = []
 var tips: Array[Vector2] = []
 var stack := [[0.0, 0.0, PI * 0.58, 15.0, 9.0, 3], [0.0, 0.0, PI * 0.42, 13.0, 7.0, 3], [0.0, 0.0, PI * 0.74, 11.0, 6.0, 2]]
 var n := 0
 while not stack.is_empty():
  var b: Array = stack.pop_back()
  var p := Vector2(float(b[0]), float(b[1]))
  var angle: float = b[2]
  var width: float = b[4]
  var steps := int(b[3])
  for s in range(steps):
   n += 1
   angle += (_rand(seed, n) - 0.5) * 0.5
   var q := p + Vector2(cos(angle), -sin(angle)) * 4.0 * scale
   segs.append([p, q, lerpf(width, width * 0.7, float(s) / steps), lerpf(width, width * 0.7, float(s + 1) / steps)])
   p = q
  if int(b[5]) > 0:
   stack.append([p.x, p.y, angle + 0.55, float(b[3]) * 0.62, maxf(1.5, width * 0.66), int(b[5]) - 1])
   stack.append([p.x, p.y, angle - 0.55, float(b[3]) * 0.62, maxf(1.5, width * 0.66), int(b[5]) - 1])
  else:
   tips.append(p)
 return {"segs": segs, "tips": tips}

static func _bake_saxaul(seed: int, size: Vector2) -> Dictionary:
 var shape := _saxaul_shape(seed, size)
 var lo := Vector2(-8, -8)
 var hi := Vector2(8, 4)
 for s in shape.segs:
  lo = lo.min(s[1])
  hi = hi.max(s[1])
 var o := -lo + Vector2(8, 8)
 var img := Image.create_empty(int(hi.x - lo.x) + 16, int(hi.y - lo.y) + 16, false, Image.FORMAT_RGBA8)
 # Dark outline pass, then the shaded wood on top.
 for s in shape.segs:
  _paint_limb(img, o, s[0], s[1], 0.0, float(s[2]) + 2.0, float(s[3]) + 2.0, [OUTLINE], seed)
 for s in shape.segs:
  _paint_limb(img, o, s[0], s[1], 0.0, s[2], s[3], SAX, seed)
 return _finish(img, o)

static func _twigs(seed: int, size: Vector2) -> Dictionary:
 return _cached("twigs%d" % seed, _bake_live.bind(int(size.x * 3.0) + 80, int(size.y * 2.0) + 80, func(c, foot): _saxaul_twigs(c, foot, size, seed, 0.0)))

static func _saxaul(node: CanvasItem, at: Vector2, size: Vector2, seed: int, time: float) -> void:
 _shadow(node, at, size.y * 0.5)
 _blit(node, _cached("saxaul%d" % seed, _bake_saxaul.bind(seed, size)), at)
 _blit(node, _twigs(seed, size), at + Vector2(roundf(sin(time * 1.6 + seed % 13) * 1.5), 0))

static func _saxaul_twigs(node, at: Vector2, size: Vector2, seed: int, time: float) -> void:
 var tips: Array = _saxaul_shape(seed, size).tips
 var greens := [Color("5f6f3c"), Color("7f8f50"), Color("9fae66"), Color("c3cb8a")]
 for i in range(tips.size()):
  var tip: Vector2 = at + tips[i]
  var sway := _wind(time * 1.6 + i) * 2.0
  for k in range(7):
   var spread := (k - 3.0) * 2.6
   var prev := tip
   var droop := 7 + (i + k) % 6
   for j in range(1, droop):
    var t := float(j) / droop
    var q := tip + Vector2(spread * minf(1.0, t * 2.5) + sway * t, -4.0 + j * 2.6 + t * t * 4.0)
    _line(node, prev, q, greens[(i + k) % 3], 1.0)
    if j % 3 == 0:
     _px(node, q.x, q.y, 1, 1, greens[3])
    prev = q

# --- Live plants ------------------------------------------------------------

## Steppe grass: back blades dark, front blades lit, a few seed heads.
static func _tuft(node, at: Vector2, size: Vector2, seed: int, time: float) -> void:
 var h := minf(size.y * 1.1, 46.0)
 var w := minf(size.x, 110.0)
 var count := maxi(12, int(w / 2.2))
 for i in range(count):
  var back := i < count / 2
  var u := _rand(seed, i)
  var bx := at.x - w * 0.5 + w * u
  var height := h * (0.4 + 0.6 * _rand(seed, 100 + i)) * (0.85 if back else 1.0)
  var lean := (u - 0.5) * 22.0 + (_rand(seed, 300 + i) - 0.5) * 8.0
  var sway := _wind(time * 1.9 + u * 7.0) * 3.0
  var tone := int(_rand(seed, 200 + i) * 3.0) + (0 if back else 2)
  var color: Color = GRASS[clampi(tone, 0, 4)]
  var prev := Vector2(bx, at.y + 3.0)
  for s in range(1, 6):
   var t := float(s) / 5.0
   var p := Vector2(bx + (lean + sway) * t * t, at.y + 3.0 - height * t)
   _line(node, prev, p, color, 2.0 if t < 0.5 else 1.0)
   if not back and t <= 0.6:
    _line(node, prev + Vector2(-1, 0), p + Vector2(-1, 0), color.lightened(0.22), 1.0)
   elif back and t <= 0.4:
    _line(node, prev + Vector2(1, 0), p + Vector2(1, 0), color.darkened(0.25), 1.0)
   prev = p
  if not back and i % 4 == 0:
   for k in range(4):
    _px(node, prev.x + (k % 2), prev.y + k * 2.0, 1, 2, GRASS[5])
  elif not back and i % 3 == 0:
   _px(node, prev.x, prev.y, 1, 1, GRASS[5])

const REED_GREENS := [Color("3f5f2c"), Color("55783a"), Color("6f9146"), Color("8aa452"), Color("a9b064"), Color("b9a865")]

## One reed stem, shared by the ambush beds and the shore clumps: a tapering
## shaded stem with nodes, two arching leaf blades with a lit midrib, and a
## cattail, a feathery panicle or a bare spike on top. dim darkens back rows.
static func reed_stem(node, base: Vector2, height: float, sway: float, seed: int, dim: float, time: float) -> void:
 var color: Color = REED_GREENS[(seed / 3) % REED_GREENS.size()].darkened(dim)
 var dark := color.darkened(0.32)
 var lit := color.lightened(0.2)
 var pts := PackedVector2Array()
 var lean := float(seed % 7 - 3) * 1.2
 for k in range(9):
  var t := k / 8.0
  pts.append(Vector2(roundf(base.x + sway * t * t + lean * t), roundf(base.y - height * t)))
 # Stem body: shadow edge, body, lit edge.
 for k in range(8):
  var t := k / 8.0
  var w := 4.0 if t < 0.45 else (3.0 if t < 0.75 else 2.0)
  node.draw_line(pts[k] + Vector2(1, 0), pts[k + 1] + Vector2(1, 0), dark, w)
  node.draw_line(pts[k], pts[k + 1], color, w - 1.0)
  if t < 0.75:
   node.draw_line(pts[k] + Vector2(-1, 0), pts[k + 1] + Vector2(-1, 0), lit, 1.0)
 # Nodes along the stem.
 var gap := 18.0 + float(seed % 5) * 3.0
 var y := gap * 0.6
 while y < height * 0.8:
  var t := y / height
  var p := Vector2(roundf(base.x + sway * t * t + lean * t), roundf(base.y - y))
  node.draw_rect(Rect2(p.x - 2, p.y, 4, 1), dark)
  node.draw_rect(Rect2(p.x - 1, p.y - 1, 2, 1), lit)
  y += gap
 # Leaf blades arching off the stem and drooping at the tip.
 for b in range(2):
  var lt := 0.28 + 0.22 * b + float((seed / 5) % 4) * 0.04
  var dir := 1.0 if (seed + b) % 2 == 0 else -1.0
  var root := Vector2(roundf(base.x + sway * lt * lt + lean * lt), roundf(base.y - height * lt))
  var reach := 14.0 + float((seed / 7) % 12)
  var flutter := _wind(time * 2.3 + seed * 0.7 + b) * 1.5
  var prev := root
  for k in range(1, 8):
   var t := k / 7.0
   var q := root + Vector2(dir * reach * t, -reach * 0.9 * t + reach * 1.1 * t * t + flutter * t).round()
   node.draw_line(prev, q, color.lightened(0.06) if t < 0.6 else color, 2.0 if t < 0.5 else 1.0)
   if t < 0.6:
    node.draw_line(prev + Vector2(0, -1), q + Vector2(0, -1), lit.lightened(0.08), 1.0)
   prev = q
 var tip := pts[8]
 match seed % 3:
  0:
   # Cattail: shaded brown cylinder on a thin spike.
   var brown := Color("6b4428").darkened(dim)
   node.draw_line(tip, tip + Vector2(0, -6), color, 1.0)
   var top := tip + Vector2(-2, 6)
   node.draw_rect(Rect2(top.x, top.y + 1, 6, 14), brown)
   node.draw_rect(Rect2(top.x + 1, top.y, 4, 16), brown)
   node.draw_rect(Rect2(top.x + 1, top.y + 2, 1, 11), Color("9a6a40").darkened(dim))
   node.draw_rect(Rect2(top.x + 2, top.y + 1, 1, 3), Color("b98b5c").darkened(dim))
   node.draw_rect(Rect2(top.x + 4, top.y + 2, 1, 12), Color("47291a").darkened(dim))
   for k in range(3):
    node.draw_rect(Rect2(top.x + 2 + (k % 2), top.y + 4 + k * 4, 1, 1), Color("4f3220").darkened(dim))
  1:
   # Feathery panicle: drooping silky strands with light seeds.
   var straw := Color("d7c58c").darkened(dim)
   var shade := Color("a8945f").darkened(dim)
   var drift := _wind(time * 1.9 + seed) * 2.0
   for k in range(7):
    var a := (k - 3.0) * 0.32
    var prev2 := tip
    for j in range(1, 6):
     var t := j / 5.0
     var q := tip + Vector2(sin(a) * 9.0 * t + drift * t * t, -6.0 * t + 9.0 * t * t * absf(sin(a)) + 2.0 * t).round()
     node.draw_line(prev2, q, shade if k % 2 else straw, 1.0)
     prev2 = q
    node.draw_rect(Rect2(prev2.x, prev2.y, 1, 1), Color("f2e6bd").darkened(dim))
  _:
   node.draw_line(tip, tip + Vector2(sway * 0.1, -7).round(), lit, 1.0)

## Reeds by the water, same stems as the ambush beds.
static func _reeds(node, at: Vector2, size: Vector2, seed: int, time: float) -> void:
 var h := minf(size.y * 1.45, 160.0)
 var w := size.x * 1.1
 var count := maxi(8, int(w / 4.0))
 for i in range(count):
  var u := _rand(seed, i)
  var s := absi(seed % 100000) + i * 37
  var bx := at.x - w * 0.5 + w * u
  var height := h * (0.55 + 0.45 * _rand(seed, 100 + i))
  var sway := _wind(time * 1.7 + u * 9.0) * 4.0
  reed_stem(node, Vector2(bx, at.y + 4.0), height, sway, s, 0.22 if i % 3 == 0 else 0.0, time)

## Calligonum: zig-zag russet twigs with pink bristly fruit.
static func _calligonum(node, at: Vector2, size: Vector2, seed: int, time: float) -> void:
 var h := size.y
 for i in range(40):
  var angle := PI * (0.14 + 0.72 * _rand(seed, i))
  var p := Vector2(at.x + (_rand(seed, 50 + i) - 0.5) * 10.0, at.y + 2.0)
  var length := h * (0.5 + 0.5 * _rand(seed, 100 + i)) / 3.0
  var sway := _wind(time * 1.5 + i) * 1.5
  var steps := int(length)
  for s in range(steps):
   var zig := 0.4 if s % 4 < 2 else -0.4
   var q := p + Vector2(cos(angle + zig) * 3.0, -absf(sin(angle + zig)) * 3.0)
   var off := Vector2(sway * s / length, 0)
   _line(node, p + off, q + off, Color("7a3f2b") if s % 5 else Color("b5673f"), 2.0 if s < steps * 0.3 else 1.0)
   p = q
  var end := p + Vector2(sway, 0)
  if i % 3 == 0:
   _dot(node, end + Vector2(0, -2), 3.0, Color("8f3448"))
   _dot(node, end + Vector2(-0.5, -2.5), 2.2, Color("cf6176"))
   _px(node, end.x - 1, end.y - 4, 1, 1, Color("f6b8c0"))
   for b in range(4):
    var a := TAU * b / 4.0 + 0.4
    _px(node, end.x + cos(a) * 3.5, end.y - 2 + sin(a) * 3.5, 1, 1, Color("e58a9a"))
  else:
   _px(node, end.x, end.y - 2, 1, 2, Color("9aae5c"))

## Anabasis saltwort: a low fan of jointed stems with red tips.
static func _anabasis(node, at: Vector2, size: Vector2, seed: int, time: float) -> void:
 var h := size.y
 for i in range(20):
  var angle := PI * (0.16 + 0.68 * float(i) / 19.0)
  var length := h * (0.5 + 0.5 * _rand(seed, i))
  var sway := _wind(time * 1.8 + i) * 1.5
  var p := Vector2(at.x, at.y + 2.0)
  var steps := int(length / 3.0)
  for s in range(steps):
   var q := p + Vector2(cos(angle) * 3.0, -sin(angle) * 3.0)
   var off := Vector2(sway * s / 6.0, 0)
   _line(node, p + off, q + off, Color("8a9a48") if s % 2 else Color("a7b04f"), 1.0)
   _px(node, q.x + off.x, q.y, 1, 1, Color("55602a"))
   p = q
  var end := p + Vector2(sway * steps / 6.0, 0)
  _dot(node, end + Vector2(0, -1), 1.6, Color("9a3f2c"))
  _px(node, end.x - 1, end.y - 2, 1, 1, Color("d9775a"))

## Ferula: tall stalk, feathery basal leaves, yellow umbels nodding in the wind.
static func _ferula(node, at: Vector2, size: Vector2, seed: int, time: float) -> void:
 var h := size.y
 var sway := _wind(time * 1.4 + float(seed % 7)) * 5.0
 var steps := 12
 var prev := at
 for s in range(1, steps + 1):
  var t := float(s) / steps
  var p := Vector2(at.x + sway * t * t, at.y - h * 0.8 * t)
  _line(node, prev, p, Color("7f7f3c"), lerpf(3.0, 2.0, t))
  _line(node, prev + Vector2(-1, 0), p + Vector2(-1, 0), Color("b2b266"), 1.0)
  if s % 3 == 0:
   _px(node, p.x - 2, p.y, 4, 1, Color("6b6b33"))
  prev = p
 var top := Vector2(at.x + sway, at.y - h * 0.8)
 for umbel in [[0.0, 0.0, 11, 12.0], [-13.0, h * 0.18, 7, 8.0], [14.0, h * 0.24, 7, 8.0]]:
  var c := top + Vector2(float(umbel[0]), float(umbel[1]))
  var rays := int(umbel[2])
  var reach: float = umbel[3]
  for k in range(rays):
   var a: float = PI * (0.08 + 0.84 * k / (float(rays) - 1.0))
   var e := c + Vector2(cos(a) * reach, -sin(a) * reach * 0.6)
   _line(node, c, e, Color("98a049"), 1.0)
   _dot(node, e, 2.0, Color("b8902a"))
   _dot(node, e + Vector2(-0.5, -0.5), 1.4, Color("e3be45"))
   _px(node, e.x - 1, e.y - 1, 1, 1, Color("f8e08a"))
 for k in range(7):
  var a := PI * (0.1 + 0.8 * k / 6.0)
  var tip := at + Vector2(cos(a) * 22.0, -sin(a) * 10.0 - 2.0)
  _line(node, at + Vector2(0, -1), tip, Color("6f8a48"), 1.0)
  for j in range(1, 6):
   var p := at.lerp(tip, j / 6.0) + Vector2(0, -1)
   _px(node, p.x, p.y - 2, 1, 2, Color("8fa85e"))
   _px(node, p.x + 1, p.y + 1, 1, 1, Color("5d773a"))
