extends RefCounted
## Cada folha contém 4 × 4 peças. O importador as reduz para 64 px por
## peça, a resolução de uma célula de 32 px na câmera de jogo (2×).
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
const CARVINGS := ["signpost", "book", "satchel", "toy", "cart_toy", "height_marks", "old_wheel", "clue"]
const SMALL := ["candles", "candles_off", "bones", "knots", "b_stump"]
## Tamanho do desenho em pixels do mundo. A base fica no centro da
## borda sul da célula, independentemente da altura do telhado.
const SIZES := {
	"well": Vector2(54, 54),
	"fountain": Vector2(84, 82), "sol_font": Vector2(84, 82),
	"oven": Vector2(44, 44), "oven_off": Vector2(44, 44),
	"market_stall": Vector2(54, 48), "forge": Vector2(46, 44),
}

static func bounds(key: String, counter := false) -> Rect2:
	if key in ["barrel", "crate"]:
		return FurnitureArt.bounds(key, "bastiao")
	var size: Vector2 = SIZES.get(key, Vector2.ONE * (22 if key in SMALL else 32))
	var base := 40.0 if key in ["fountain", "sol_font"] else 32.0
	if counter:
		# O vendedor fica na célula logo atrás do balcão.
		size = Vector2(44, 36) if key == "forge" else Vector2(50, 40)
		base = 36.0
	elif key.begins_with("market_") and key != "market_stall":
		# Expositores de loja ficam lado a lado com o lojista.
		size = Vector2(36, 40)
	return Rect2(Vector2(16 - size.x * 0.5, base - size.y), size)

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
	if key in ["barrel", "crate"]:
		return FurnitureArt.texture(key, "bastiao")
	if _textures.has(key):
		return _textures[key]
	var carved := key in CARVINGS
	var i := CARVINGS.find(key) if carved else KEYS.find(key)
	if i < 0:
		return null
	var tex := AtlasTexture.new()
	tex.atlas = WOOD if carved else SHEETS[i >> 4]
	var size := Vector2.ONE * (32 if carved else 64)
	tex.region = Rect2(Vector2(i % 4, (i >> 2) % 4) * size, size)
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
	node.centered = true
	node.region_enabled = false
	var rect := bounds(key)
	node.scale = rect.size / node.texture.get_size()
	node.offset = (rect.get_center() - Vector2(16,16)) / node.scale
