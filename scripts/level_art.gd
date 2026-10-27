extends RefCounted
## Runtime atlas regions preserve generated source images without destructive edits.
const CHARACTERS = preload("res://art/source/02-characters-poses.png")
const ENVIRONMENT = preload("res://art/source/03-environments.png")
const OBJECTS = preload("res://art/source/04-tiles-props-ui.png")

const REGIONS := {
	"idle": Rect2(16, 22, 216, 228),
	"run0": Rect2(254, 58, 226, 192),
	"run1": Rect2(495, 58, 223, 192),
	"jump": Rect2(737, 19, 218, 229),
	"attack": Rect2(942, 83, 403, 167),
	"dodge": Rect2(1317, 113, 210, 136),
	"horse": Rect2(1230, 288, 301, 230),
	"elder": Rect2(982, 309, 220, 210),
	"boar_idle": Rect2(7, 829, 244, 174),
	"boar_charge": Rect2(258, 850, 221, 153),
	"boar_hurt": Rect2(493, 809, 171, 194),
	"boar_down": Rect2(657, 887, 263, 117)
}
const PROP_REGIONS := {
	"grass": Rect2(208, 74, 151, 160),
	"dirt": Rect2(559, 83, 136, 153),
	"rock": Rect2(838, 374, 153, 125),
	"yurt": Rect2(19, 304, 389, 302),
	"tree": Rect2(399, 247, 250, 386),
	"reeds": Rect2(650, 336, 194, 289),
	"fence": Rect2(994, 345, 221, 163),
	"crate": Rect2(1313, 525, 135, 113),
	"banner": Rect2(1215, 295, 141, 349),
	"left": Rect2(39, 661, 148, 151),
	"right": Rect2(193, 661, 150, 151),
	"attack": Rect2(351, 661, 148, 151),
	"jump": Rect2(505, 661, 150, 151),
	"dodge": Rect2(664, 661, 148, 151),
	"heart": Rect2(1185, 674, 117, 113),
	"empty_heart": Rect2(1311, 674, 118, 113),
	"portrait": Rect2(1287, 790, 211, 199)
}

func icon(name: String) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = OBJECTS
	texture.region = PROP_REGIONS[name]
	return texture

func sprite(node: Node2D, name: String, at: Vector2, scale_factor: float, direction: float = 1, tint := Color.WHITE) -> void:
	var region: Rect2 = REGIONS[name]
	var pivot := region.size.x * 0.5
	if name == "attack":
		pivot = 102
	elif name == "idle":
		pivot = 85
	elif name == "dodge":
		pivot = 105
	node.draw_set_transform(at, 0, Vector2(direction * scale_factor, scale_factor))
	node.draw_texture_rect_region(CHARACTERS, Rect2(-pivot, -region.size.y, region.size.x, region.size.y), region, tint)
	node.draw_set_transform(Vector2.ZERO)

func prop(node: Node2D, name: String, at: Vector2, size: Vector2, tint := Color.WHITE) -> void:
	node.draw_texture_rect_region(OBJECTS, Rect2(at - Vector2(size.x * 0.5, size.y), size), PROP_REGIONS[name], tint)

func background(node: Node2D, camera: float, size: Vector2) -> void:
	node.draw_rect(Rect2(Vector2.ZERO, size), Color("8ed2ea"))
	node.draw_texture_rect_region(ENVIRONMENT, Rect2(-camera * 0.22, 0, 4600, 550), Rect2(0, 0, 2172, 266))

func ground(node: Node2D, camera: float, width: float, floor_y: float) -> void:
	for i in range(-1, int(width / 64) + 2):
		var x := i * 64.0 - fmod(camera, 64)
		for row in range(3):
			var region: Rect2 = PROP_REGIONS["grass" if row == 0 else "dirt"]
			node.draw_texture_rect_region(OBJECTS, Rect2(x, floor_y + row * 64, 65, 65), region)
