class_name Respawn
extends RefCounted
## Onde o jogador renasce: o assentamento conhecido mais próximo de onde caiu.
## Cidades, portos e vilas contam depois de descobertos no mapa-múndi; ruínas,
## nunca. Quem ainda não descobriu nenhum volta ao Bastião.

const LAYOUT := "res://data/world_layout.json"
const WORLD := "overworld"
const HOME := "bastiao"
const KINDS := ["city", "port", "village"]
## Entradas da Cripta e da Caverna, fixas em build_overworld.gd.
const OLD_ENTRANCES := {"crypt": Vector2i(-30, -23), "cave": Vector2i(40, -31)}

static var _places: Array = []        # {id, name, cell}
static var _entrances: Dictionary = {}

static func _load() -> void:
	if not _places.is_empty():
		return
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	for s: Dictionary in layout.settlements:
		if s.type in KINDS:
			_places.append({"id": s.id, "name": s.name, "cell": Vector2i(s.cell[0], s.cell[1])})
	_entrances = OLD_ENTRANCES.duplicate()
	for d: Dictionary in layout.dungeons:
		_entrances[d.map_id] = Vector2i(d.cell[0], d.cell[1])
	for id: String in FinaleMap.all():
		if FinaleMap.def(id).has("entrance"):
			_entrances[id] = FinaleMap.to_cell(FinaleMap.def(id).entrance.cell)

## Célula do mundo aberto que representa `cell` do mapa `map_id`: numa
## masmorra, a entrada dela.
static func world_cell(map_id: String, cell: Vector2i) -> Vector2i:
	_load()
	return cell if map_id == WORLD else _entrances.get(map_id, Vector2i.ZERO)

static func is_known(place: Dictionary) -> bool:
	return MapFog.is_revealed(WORLD, place.cell)

## {id, name, cell} do destino para quem caiu em `cell` do mapa `map_id`.
static func nearest(map_id: String, cell: Vector2i) -> Dictionary:
	var from := Vector2(world_cell(map_id, cell))
	var best := {}
	for place: Dictionary in _places:
		if is_known(place) and (best.is_empty() or from.distance_squared_to(place.cell) < from.distance_squared_to(best.cell)):
			best = place
	return best if not best.is_empty() else _places.filter(func(p: Dictionary) -> bool: return p.id == HOME)[0]

## Leva o jogador ao assentamento, já recuperado. Troca de mapa se preciso.
static func go(player: Node2D, place: Dictionary) -> void:
	if WorldManager.current_map_id != WORLD:
		WorldManager.load_map_now(WORLD)
	var cell: Vector2i = Geography.safe_cell(place.cell, player).cell
	player.revive_at(Grid.cell_to_world(cell))
	WorldManager.start_life()
