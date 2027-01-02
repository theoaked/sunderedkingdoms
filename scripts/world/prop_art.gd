extends RefCounted
## Recortes e deslocamentos em pixels nativos de build_world_props.py.
const SHEETS := [
	preload("res://assets/tiles/town_relics.png"),
	preload("res://assets/tiles/story_relics.png"),
	preload("res://assets/tiles/trail_relics.png"),
	preload("res://assets/tiles/craft_relics.png")
]
const KEYS := [
	"well", "fountain", "signpost", "market_stall",
	"market_armas", "market_armaduras", "market_pocoes", "market_magia",
	"market_guilda", "market_banco", "forge", "oven",
	"crate", "barrel", "chest", "chest_open",
	"tablet", "book", "notice", "letters",
	"scale", "knots", "cups", "plates",
	"candles", "toy", "sacks", "basin",
	"idol", "bones", "seat", "bell",
	"cairn", "brazier", "totem", "altar",
	"satchel", "clue", "wreck", "b_stump",
	"grave", "campfire", "bench", "anvil",
	"cage", "sol_jars", "rune", "banner",
	"oven_off", "brazier_off", "campfire_off", "candles_off",
	"sol_font", "rune_off", "b_slate", "b_marco",
	"sol_desk", "relogio", "corneta", "gate",
	"crystal", "herbs", "lever", "lever_on"
]
const WOOD := preload("res://assets/tiles/woodwork.png")
const CARVINGS := ["cart_toy", "height_marks", "old_wheel"]
static var _frames: Dictionary = {}

static func frame(key: String) -> Array:
	if _frames.is_empty():
		_frames = JSON.parse_string(FileAccess.get_file_as_string("res://assets/tiles/relics.json"))
	return _frames.get(key, [])

static func bounds(key: String, counter := false) -> Rect2:
	var f := frame(key)
	if f.is_empty():
		return Rect2(0, 0, 32, 32)
	return Rect2(f[5], f[6] + (4 if counter else 0), f[3], f[4])

static var _textures := {}

static func overhang(rect: Rect2) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	# A margem transparente das folhas já absorve dois pixels por lado.
	for y in range(floori(rect.position.y / 32), ceili(rect.end.y / 32)):
		for x in range(floori(rect.position.x / 32), ceili(rect.end.x / 32)):
			var dir := Vector2i(x,y)
			if dir != Vector2i.ZERO and rect.grow(-2).intersects(Rect2(Vector2(dir*32), Vector2(32,32))):
				cells.append(dir)
	return cells

static func texture(key: String) -> AtlasTexture:
	if _textures.has(key):
		return _textures[key]
	var tex := AtlasTexture.new()
	if key in CARVINGS:
		var i := CARVINGS.find(key) + 4
		tex.atlas = WOOD
		tex.region = Rect2(i % 4 * 32, 32, 32, 32)
	else:
		var f := frame(key)
		if f.is_empty():
			return null
		tex.atlas = SHEETS[int(f[0])]
		tex.region = Rect2(f[1], f[2], f[3], f[4])
	tex.filter_clip = true
	_textures[key] = tex
	return tex

static func draw(canvas: Node2D, origin: Vector2, key: String, counter := false) -> bool:
	var tex := texture(key)
	if not tex:
		return false
	var rect := bounds(key, counter)
	rect.position += origin
	canvas.draw_texture_rect(tex, rect, false)
	return true

static func sprite(node: Sprite2D, key: String) -> void:
	node.texture = texture(key)
	node.centered = false
	node.region_enabled = false
	var rect := bounds(key)
	node.scale = Vector2.ONE
	node.offset = rect.position - Vector2(16,16)
