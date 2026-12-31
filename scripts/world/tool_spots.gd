extends Node2D
## Põe no mapa os lugares que só abrem com uma ferramenta: mourões de
## travessia, jangadas, paredes rachadas e baús na lava. Os lugares vêm de
## data/tool_spots.json (gerado por tools/build_tool_spots.gd), então o mundo não
## precisa ser refeito. Cada um aparece desde o começo, para o jogador saber
## aonde voltar.

const PATH := "res://data/tool_spots.json"
const Spot := preload("res://scripts/world/tool_spot.gd")
const Tools := preload("res://scripts/world/tools.gd")
const Raft := preload("res://assets/tiles/raft.png")

static var _data: Dictionary = {}
static var _lava_of := {}

var map: Node2D
var spots: Array[Node2D] = []

static func list_of(map_id: String) -> Array:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data.get(map_id, [])

static func cell(value: Array) -> Vector2i:
	return Vector2i(int(value[0]), int(value[1]))

func setup(p_map: Node2D) -> void:
	map = p_map
	name = "ToolSpots"
	y_sort_enabled = true

func _ready() -> void:
	add_to_group("tool_spots")
	var open := {}
	for info: Dictionary in list_of(map.map_id):
		match String(info.kind):
			"cross", "raft":
				var a := _spot(info, "post", cell(info.a), cell(info.b))
				var b := _spot(info, "post", cell(info.b), cell(info.a))
				a.other = b
				b.other = a
				if info.kind == "raft":
					_raft(info, open)
			"shortcut":
				var a := _spot(info, "crack", cell(info.a), cell(info.b))
				var b := _spot(info, "crack", cell(info.b), cell(info.a))
				a.other = b
				b.other = a
			"niche":
				_spot(info, "niche", cell(info.a), cell(info.b))
			"lava":
				_chest(info, cell(info.at))
	Grid.set_player_cells(map, open, _lava() if _has_lava() else {})

func _has_lava() -> bool:
	return map.map_id == "overworld" or list_of(map.map_id).any(func(i: Dictionary) -> bool: return i.kind == "lava")

func _spot(info: Dictionary, kind: String, at: Vector2i, to: Vector2i) -> Node2D:
	var s := Spot.new()
	s.setup(info, kind, at, to)
	s.position = to_local(Grid.cell_to_world(at))
	add_child(s)
	spots.append(s)
	return s

func _chest(info: Dictionary, at: Vector2i) -> void:
	var chest := (load("res://scenes/world/chest.tscn") as PackedScene).instantiate()
	chest.name = String(info.id)
	chest.chest_id = String(info.id)
	chest.position = to_local(Grid.cell_to_world(at))
	add_child(chest)

## Jangada de 3 × 3 células: só o jogador pisa nela.
func _raft(info: Dictionary, open: Dictionary) -> void:
	var c := cell(info.at)
	var chest_at := cell(info.chest)
	for y in range(-1, 2):
		for x in range(-1, 2):
			if c + Vector2i(x, y) != chest_at:
				open[c + Vector2i(x, y)] = true
	var s := Sprite2D.new()
	s.texture = Raft
	s.scale = Vector2(0.5, 0.5)
	s.position = to_local(Grid.cell_to_world(c))
	s.z_index = -1 if map.map_id != "overworld" else 0
	s.y_sort_enabled = false
	# Desenha antes de quem pisa nela.
	s.offset = Vector2(0, 0)
	add_child(s)
	move_child(s, 0)
	_chest(info, chest_at)

## Toda a lava do mapa, em células. O mapa não muda durante a partida: a busca
## é feita uma vez, e o motor filtra os tiles (o mundo tem 650 mil).
func _lava() -> Dictionary:
	if _lava_of.has(map.map_id):
		return _lava_of[map.map_id]
	var out := {}
	var layer: TileMapLayer = map.get_ground()
	if layer == null or layer.tile_set.get_custom_data_layer_by_name("name") < 0:
		return out
	var tiles := layer.tile_set
	for i in tiles.get_source_count():
		var id := tiles.get_source_id(i)
		var atlas := tiles.get_source(id) as TileSetAtlasSource
		if atlas == null:
			continue
		for t in atlas.get_tiles_count():
			var at := atlas.get_tile_id(t)
			if String(atlas.get_tile_data(at, 0).get_custom_data("name")) != "lava":
				continue
			for c in layer.get_used_cells_by_id(id, at):
				out[Grid.world_to_cell(layer.to_global(layer.map_to_local(c)))] = true
	_lava_of[map.map_id] = out
	return out
