extends Node2D
## Desenho das masmorras e peças compartilhadas com o mundo aberto.
## Índices de tools/build_architecture.py. Cada cenário conserva sua TileMap de colisão.
const WALLS := preload("res://assets/tiles/architecture.png")
const PROPS := preload("res://assets/tiles/structure_props.png")
const SCONCE := preload("res://assets/tiles/wall_torch.png")
const GLOW := preload("res://assets/tiles/torch_light.png")
const TORCH_FPS := 9.0
const FLICKER := [0.93, 1.0, 0.95, 0.85, 0.94, 0.98, 0.90, 0.84]
const STATUES := preload("res://assets/tiles/sacred/Oito.png")
enum God { VULKOR, SOLVIA, MAELGOTH, AURELIA, VAELEN, SYLVARA, NOCTIS, KAELOR }
const CULTS := {
	"crypt": [God.MAELGOTH, God.KAELOR, God.MAELGOTH, God.NOCTIS],
	"dg_catacumbas": [God.MAELGOTH, God.SOLVIA, God.MAELGOTH, God.AURELIA],
	"dg_tumba": [God.KAELOR, God.NOCTIS, God.SOLVIA, God.MAELGOTH],
	"dg_cripta_gelo": [God.KAELOR, God.VULKOR, God.KAELOR, God.MAELGOTH],
}
const Relics := preload("res://scripts/world/prop_art.gd")
const Depth := preload("res://scripts/world/depth_order.gd")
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
## Quinas NE, SE, SO e NO, como pares de índices de SIDES.
const CORNERS := [[0, 1], [1, 2], [2, 3], [3, 0]]

enum Piece { WALL, FENCE, DOCK, MASS }
var _solids := {}
var _floors: Array[Vector2i] = []
var _lights: Array[Vector2] = []
var _torches: Array[Sprite2D] = []
var _glows: Array[Sprite2D] = []
var _elapsed := 0.0
## Chão e topo das paredes, sob todo mundo.
var _base := Node2D.new()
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
		pos += Vector2(6,5) if kind == Piece.WALL else Vector2(4,3)
	var tint := Color(0.08,0.06,0.14,0.31) if shadow else Color.WHITE
	canvas.draw_texture_rect_region(WALLS, Rect2(pos, Vector2(32,32)), Rect2(uv, Vector2(32,32)), tint)

## Rocha ou parede de masmorra, inteira dentro da própria célula. As quinas
## côncavas entram por cima: a máscara só conhece os quatro lados.
static func draw_mass(canvas: Node2D, solids: Dictionary, cell: Vector2i, style: int) -> void:
	var mask := connections(solids, cell)
	draw_piece(canvas, cell, style, Piece.MASS, mask)
	for i in 4:
		var a: int = CORNERS[i][0]
		var b: int = CORNERS[i][1]
		if mask & 1 << a and mask & 1 << b and not solids.has(cell + SIDES[a] + SIDES[b]):
			canvas.draw_texture_rect_region(WALLS, Rect2(Vector2(cell * 32), Vector2(32, 32)),
				Rect2(Vector2(8 + i, style + 23) * 32, Vector2(32, 32)))

static func connections(cells: Dictionary, cell: Vector2i) -> int:
	var mask := 0
	for i in 4:
		if cells.has(cell + SIDES[i]):
			mask |= 1 << i
	return mask

func setup(ground: TileMapLayer, map_id: String) -> void:
	_style = MATERIALS.find(map_id)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Objetos e criaturas dividem o z 0 e a ordenação por Y. A parede não sai da
	# própria célula, então é chão.
	# Chão: tiles -3, piso -2, marcas e avisos -1 (ver BigMoment.ground_layer).
	y_sort_enabled = true
	ground.get_parent().z_index = -3
	_base.z_index = -2
	_base.draw.connect(_draw_base)
	add_child(_base)
	var backdrop := Polygon2D.new()
	var bounds := Rect2(ground.get_used_rect().grow(64))
	backdrop.polygon = PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y)])
	backdrop.scale = Vector2(32,32)
	backdrop.color = Color("#110f1b")
	backdrop.z_index = -4
	add_child(backdrop)
	for c in ground.get_used_cells():
		var key := String(ground.get_cell_tile_data(c).get_custom_data("name"))
		if "_wall" in key or key.begins_with("brick_gray"):
			_solids[c] = true
		elif key != "lava" and "water" not in key and not key.begins_with("sea_"):
			_floors.append(c)
	var objects: TileMapLayer = ground.get_node("../Objects")
	objects.self_modulate.a = 0.0
	var cult: Array = CULTS.get(map_id, God.values())
	var statue_index := 0
	for c in objects.get_used_cells():
		var key := String(objects.get_cell_tile_data(c).get_custom_data("name"))
		if key == "campfire":
			_lights.append(objects.map_to_local(c) - Vector2(0,10))
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.position = objects.map_to_local(c)
		sprite.region_enabled = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if key == "torch":
			# A arandela inteira cabe na face da parede de 32 px.
			sprite.texture = SCONCE
			sprite.region_enabled = false
			sprite.hframes = 8
			sprite.frame = hash(c) % sprite.hframes
			sprite.offset = Vector2(-8, -10)
			_torches.append(sprite)
			var light := Sprite2D.new()
			light.texture = GLOW
			light.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			light.position = sprite.position - Vector2(0, 3)
			light.modulate.a = FLICKER[sprite.frame]
			_glows.append(light)
			_base.add_child(light)
		elif key == "statue":
			sprite.texture = STATUES
			sprite.offset = Vector2(-32, -44)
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
		# Ordena pelo pé da célula, e não pelo centro, onde empataria com quem
		# está na mesma fileira. O desconto mantém a arte no mesmo pixel.
		var foot := Depth.sort_y(c)
		sprite.offset.y -= foot - sprite.position.y
		sprite.position.y = foot
		add_child(sprite)
	set_process(not _torches.is_empty())

func _process(delta: float) -> void:
	_elapsed += delta * TORCH_FPS
	var step := floori(_elapsed)
	if step < 1:
		return
	_elapsed -= step
	for i in _torches.size():
		var torch := _torches[i]
		torch.frame = (torch.frame + step) % torch.hframes
		_glows[i].modulate.a = FLICKER[torch.frame]

func _draw_base() -> void:
	for c in _floors:
		var variant := hash(c) % 7
		if posmod(c.x, 5) == 2 and posmod(c.y, 5) == 2 and connections(_solids,c) == 0:
			variant = 7
		var uv := Vector2(variant, _style+23) * 32
		_base.draw_texture_rect_region(WALLS, Rect2(Vector2(c*32), Vector2(32,32)), Rect2(uv, Vector2(32,32)))
	for c: Vector2i in _solids:
		draw_mass(_base, _solids, c, _style)
		# Sombras nos pisos adjacentes, sempre abaixo da escada e dos personagens.
		for dir in [Vector2i.DOWN, Vector2i.RIGHT]:
			if _solids.has(c + dir):
				continue
			var pos := Vector2((c + dir) * 32)
			for i in 3:
				var size := Vector2(32, 3) if dir == Vector2i.DOWN else Vector2(3, 32)
				_base.draw_rect(Rect2(pos + Vector2(dir) * (i * 3), size), Color(0.07,0.04,0.14,0.39 - i*0.13))
	for pos in _lights:
		for radius in range(38, 6, -4):
			_base.draw_circle(pos, radius, Color(1.0,0.56,0.16,0.045))
