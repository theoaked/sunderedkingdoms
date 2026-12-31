extends Node2D
## Desenho das masmorras e peças compartilhadas com o mundo aberto.
## Índices de tools/build_architecture.py. Cada cenário conserva sua TileMap de colisão.
const WALLS := preload("res://assets/tiles/architecture.png")
const PROPS := preload("res://assets/tiles/structure_props.png")
const STATUES := preload("res://assets/tiles/sacred/Oito.png")
enum God { VULKOR, SOLVIA, MAELGOTH, AURELIA, VAELEN, SYLVARA, NOCTIS, KAELOR }
const CULTS := {
	"crypt": [God.MAELGOTH, God.KAELOR, God.MAELGOTH, God.NOCTIS],
	"dg_catacumbas": [God.MAELGOTH, God.SOLVIA, God.MAELGOTH, God.AURELIA],
	"dg_tumba": [God.KAELOR, God.NOCTIS, God.SOLVIA, God.MAELGOTH],
	"dg_cripta_gelo": [God.KAELOR, God.VULKOR, God.KAELOR, God.MAELGOTH],
}
const Relics := preload("res://scripts/world/prop_art.gd")
const MATERIALS := ["forest", "desert", "snow", "plains", "ruin",
	"crypt", "cave", "dg_raizes", "dg_mina", "dg_catacumbas", "dg_forte", "dg_farol",
	"dg_tumba", "dg_ninho", "dg_cripta_gelo", "dg_wyrm", "dg_coracao", "dg_abismo"]
## "wall_end", "gate_e" e "gate_s" rematam as pontas da muralha. "gate" é o portão
## de madeira de prop_art.gd: nome repetido lá troca o desenho daqui.
const ITEMS := ["wall_end", "entry", "stairs", "well", "fountain", "market_stall", "forge", "statue",
	"crate", "barrel", "chest", "signpost", "tribal_tent", "tribal_totem", "campfire", "torch",
	"gate_e", "gate_s", "chest_open", "merlon",
	"market_armas", "market_armaduras", "market_pocoes", "market_magia", "market_guilda", "market_banco"]
const SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
enum Piece { WALL, FENCE, DOCK, MASS }
var _solids := {}
var _floors: Array[Vector2i] = []
var _lights: Array[Vector2] = []
var _front := Node2D.new()
var _style: int

static func style_for(cell: Vector2i) -> int:
	var biome := WorldRegions.biome(WorldRegions.region_at("overworld", cell))
	return maxi(0, MATERIALS.find(biome))

static func draw_item(canvas: Node2D, origin: Vector2, key: String, style: int, counter := false) -> void:
	if Relics.draw(canvas, origin, key, counter):
		return
	var uv := Vector2(ITEMS.find(key), style) * 64
	canvas.draw_texture_rect_region(PROPS, Rect2(origin - Vector2(16, 26), Vector2(64, 64)),
		Rect2(uv, Vector2(64, 64)))

static func draw_piece(canvas: Node2D, cell: Vector2i, style: int, kind: Piece, mask: int, shadow := false) -> void:
	var alt := 0
	if kind == Piece.WALL or kind == Piece.MASS:
		alt = 16 if hash(cell) % 3 == 0 else 0
	var row := style + 10 if kind == Piece.MASS else style * 3 + kind
	var uv := Vector2(mask + alt, row) * 32
	var pos := Vector2(cell * 32)
	if shadow:
		pos += Vector2(7,8) if kind == Piece.WALL else Vector2(4,5)
	var tint := Color(0.08,0.06,0.14,0.31) if shadow else Color.WHITE
	canvas.draw_texture_rect_region(WALLS, Rect2(pos, Vector2(32,32)), Rect2(uv, Vector2(32,32)), tint)

## Na projeção (x-z, y-z) só as três células a sudeste podem cobrir uma face.
static func mass_mask(solids: Dictionary, cell: Vector2i) -> int:
	var mask := int(solids.has(cell + Vector2i.DOWN)) + 2 * int(solids.has(cell + Vector2i.RIGHT))
	if solids.has(cell + Vector2i.ONE):
		mask |= 4
	return mask

## A face que avança sobre o piso deve passar na frente dos pés, mas
## só no trecho coberto pela projeção. O resto da parede fica no fundo.
static func draw_front(canvas: Node2D, solids: Dictionary, style: int = -1, bounds := Rect2i()) -> void:
	var edges := {}
	for cell: Vector2i in solids:
		for dir in [Vector2i.UP, Vector2i.LEFT, -Vector2i.ONE]:
			var floor_cell: Vector2i = cell + dir
			if not solids.has(floor_cell) and (style < 0 or bounds.has_point(floor_cell)):
				edges[floor_cell] = style if style >= 0 else solids[cell]
	for cell: Vector2i in edges:
		var uv := Vector2(24 + mass_mask(solids, cell), int(edges[cell]) + 10) * 32
		canvas.draw_texture_rect_region(WALLS, Rect2(Vector2(cell*32), Vector2(32,32)),
			Rect2(uv, Vector2(32,32)))

static func connections(cells: Dictionary, cell: Vector2i) -> int:
	var mask := 0
	for i in 4:
		if cells.has(cell + SIDES[i]):
			mask |= 1 << i
	return mask

func setup(ground: TileMapLayer, map_id: String) -> void:
	_style = MATERIALS.find(map_id)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	y_sort_enabled = true
	z_index = -1
	ground.get_parent().z_index = -2
	var backdrop := Polygon2D.new()
	var bounds := Rect2(ground.get_used_rect().grow(64))
	backdrop.polygon = PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y)])
	backdrop.scale = Vector2(32,32)
	backdrop.color = Color("#110f1b")
	backdrop.z_index = -3
	add_child(backdrop)
	for c in ground.get_used_cells():
		var key := String(ground.get_cell_tile_data(c).get_custom_data("name"))
		if "_wall" in key or key.begins_with("brick_gray"):
			_solids[c] = true
		elif key != "lava" and "water" not in key and not key.begins_with("sea_"):
			_floors.append(c)
	_front.name = "WallFront"
	_front.z_index = 2
	_front.draw.connect(draw_front.bind(_front, _solids, _style, ground.get_used_rect()))
	add_child(_front)
	var objects: TileMapLayer = ground.get_node("../Objects")
	objects.self_modulate.a = 0.0
	var cult: Array = CULTS.get(map_id, God.values())
	var statue_index := 0
	for c in objects.get_used_cells():
		var key := String(objects.get_cell_tile_data(c).get_custom_data("name"))
		if key in ["torch","campfire"]:
			_lights.append(objects.map_to_local(c) - Vector2(6,10))
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.position = objects.map_to_local(c)
		sprite.region_enabled = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if key == "statue":
			sprite.texture = STATUES
			sprite.offset = Vector2(-32, -42)
			sprite.region_rect = Rect2(cult[statue_index % cult.size()] * 64, _style * 64, 64, 64)
			statue_index += 1
		elif Relics.texture(key):
			Relics.sprite(sprite, key)
		elif ITEMS.has(key):
			sprite.texture = PROPS
			sprite.offset = Vector2(-32, -42)
			sprite.region_rect = Rect2(Vector2(ITEMS.find(key), _style)*64, Vector2(64,64))
		else:
			var source := objects.tile_set.get_source(objects.get_cell_source_id(c)) as TileSetAtlasSource
			sprite.texture = source.texture
			sprite.offset = Vector2(-16,-16)
			sprite.region_rect = source.get_tile_texture_region(objects.get_cell_atlas_coords(c))
		add_child(sprite)

func _draw() -> void:
	for c in _floors:
		var variant := hash(c) % 7
		if posmod(c.x, 5) == 2 and posmod(c.y, 5) == 2 and connections(_solids,c) == 0:
			variant = 7
		var uv := Vector2(8+variant, _style+10) * 32
		draw_texture_rect_region(WALLS, Rect2(Vector2(c*32), Vector2(32,32)), Rect2(uv, Vector2(32,32)))
	for c: Vector2i in _solids:
		draw_piece(self, c, _style, Piece.MASS, mass_mask(_solids, c))
		# Sombras nos pisos adjacentes, sempre abaixo da escada e dos personagens.
		for dir in [Vector2i.DOWN, Vector2i.RIGHT]:
			if _solids.has(c + dir):
				continue
			var pos := Vector2((c + dir) * 32)
			for i in 3:
				var size := Vector2(32, 3) if dir == Vector2i.DOWN else Vector2(3, 32)
				draw_rect(Rect2(pos + Vector2(dir) * (i * 3), size), Color(0.07,0.04,0.14,0.39 - i*0.13))
	for pos in _lights:
		for radius in range(38, 6, -4):
			draw_circle(pos, radius, Color(1.0,0.56,0.16,0.045))
