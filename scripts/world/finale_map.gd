class_name FinaleMap
extends RefCounted
## Mapas dos finais: `data/finales/<map_id>.json`, desenhados em texto e
## montados na hora, sem cena gravada. Formato em docs/desenvolvimento/conteudo/historia.md.

const DIR := "res://data/finales"
const TILESET := "res://assets/tiles/world_tileset.tres"
static var _defs: Dictionary = {}
static var _loaded := false
## nome do tile -> [fonte, coordenada]
static var _tiles: Dictionary = {}

static func all() -> Dictionary:
	if not _loaded:
		_loaded = true
		if DirAccess.dir_exists_absolute(DIR):
			for file in DirAccess.get_files_at(DIR):
				if file.get_extension() == "json":
					_defs[file.get_basename()] = Lang.json(DIR.path_join(file))
	return _defs

static func has(map_id: String) -> bool:
	return all().has(map_id)

static func def(map_id: String) -> Dictionary:
	return all().get(map_id, {})

## Só para testes: mapa que não está em arquivo.
static func register(map_id: String, data: Dictionary) -> void:
	all()[map_id] = data

## Material do relevo e da escada (architecture.gd → MATERIALS).
static func material(map_id: String) -> String:
	return String(def(map_id).get("material", map_id))

static func ambience(map_id: String) -> String:
	return String(def(map_id).get("ambience", "cave"))

static func to_cell(at: Array) -> Vector2i:
	return Vector2i(int(at[0]), int(at[1]))

## Célula de uma marca do desenho (uma letra), ou a primeira delas.
static func mark(map_id: String, letter: String) -> Vector2i:
	var rows: Array = def(map_id).get("rows", [])
	for y in rows.size():
		var x := String(rows[y]).find(letter)
		if x >= 0:
			return Vector2i(x, y)
	return Vector2i(-1, -1)

## Lugar escrito como [x, y] ou como a letra de uma marca.
static func place(map_id: String, at: Variant) -> Vector2i:
	return to_cell(at) if at is Array else mark(map_id, String(at))

## Regiões (nível, saque e enquadramento da sala do chefe) para o WorldRegions.
static func regions() -> Array:
	var out: Array = []
	for id: String in all():
		var d := def(id)
		var base := {"id": id, "name": d.name, "map": id, "biome": "dungeon", "loot_biome": d.get("loot_biome", "forest"),
			"level": d.level, "loot_tier": int(d.get("tier", 2)), "priority": 0, "rects": []}
		out.append(base)
		if d.has("boss_room"):
			var top := int(d.level[1])
			out.append(base.merged({"id": id + "_boss", "level": [top, top], "priority": 20, "rects": [d.boss_room]}, true))
	return Lang.list(out, false)

# ------------------------------------------------------------------ montagem

static func _tile(name: String) -> Array:
	if _tiles.is_empty():
		var set_: TileSet = load(TILESET)
		for s in set_.get_source_count():
			var id := set_.get_source_id(s)
			var src := set_.get_source(id) as TileSetAtlasSource
			if src == null:
				continue
			for i in src.get_tiles_count():
				var at := src.get_tile_id(i)
				var key := String(src.get_tile_data(at, 0).get_custom_data("name"))
				if not key.is_empty() and not _tiles.has(key):
					_tiles[key] = [id, at]
	if not _tiles.has(name):
		push_error("FinaleMap: tile desconhecido: %s" % name)
		return [0, Vector2i.ZERO]
	return _tiles[name]

static func has_tile(name: String) -> bool:
	_tile("dirt_0")
	return _tiles.has(name)

static func build(map_id: String) -> GameMap:
	var d := def(map_id)
	var map := GameMap.new()
	map.map_id = map_id
	map.display_name = String(d.name)
	map.is_dungeon = true
	var tiles := Node2D.new()
	tiles.name = "Tiles"
	map.add_child(tiles)
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = load(TILESET)
	ground.add_to_group("minimap_ground")
	tiles.add_child(ground)
	var objects := TileMapLayer.new()
	objects.name = "Objects"
	objects.tile_set = ground.tile_set
	tiles.add_child(objects)
	var legend: Dictionary = d.legend
	var things: Dictionary = d.get("objects", {})
	var fallback := String(d.get("floor", "."))
	for y: int in d.rows.size():
		var row := String(d.rows[y])
		for x in row.length():
			var c := Vector2i(x, y)
			var ch := row[x]
			if things.has(ch):
				var o := _tile(String(things[ch]))
				objects.set_cell(c, o[0], o[1])
			var names: Variant = legend.get(ch, legend[fallback])
			var t := _tile(String(names[absi(hash(c)) % names.size()] if names is Array else names))
			ground.set_cell(c, t[0], t[1])
	var spawn := Marker2D.new()
	spawn.name = "PlayerSpawn"
	spawn.position = Grid.cell_to_world(mark(map_id, "S"))
	spawn.add_to_group("spawn_point")
	map.add_child(spawn)
	for letter in ["X", "Z"]:
		var at := mark(map_id, letter)
		if at.x >= 0:
			map.add_child(_exit("Exit" + letter, at, "overworld", "From_" + map_id, Lang.t("E para sair"), "up"))
	var count := 0
	for s: Dictionary in d.get("spawners", []):
		count += 1
		var sp := (load("res://scenes/world/enemy_spawner.tscn") as PackedScene).instantiate()
		sp.name = "Spawn%d" % count
		sp.mob_id = String(s.mob)
		sp.fixed_level = int(s.get("level", 0))
		sp.leash_range = float(s.get("leash", 260.0))
		sp.position = Grid.cell_to_world(place(map_id, s.at))
		map.add_child(sp)
	return map

static func _exit(node_name: String, cell: Vector2i, target: String, spawn: String, prompt: String, style: String) -> MapExit:
	var e := MapExit.new()
	e.name = node_name
	e.position = Grid.cell_to_world(cell)
	e.target_map = target
	e.target_spawn = spawn
	e.prompt = prompt
	e.stairs_style = style
	return e

## Entradas dos finais no mundo aberto, com a volta logo abaixo da escada.
static func add_entrances(world: Node2D) -> void:
	for id: String in all():
		var gate: Dictionary = def(id).get("entrance", {})
		if gate.is_empty() or String(gate.get("map", "overworld")) != String(world.get("map_id")):
			continue
		var e := _exit("Entrance_" + id, to_cell(gate.cell), id, "PlayerSpawn", String(gate.get("prompt", Lang.t("E para entrar"))), "down")
		e.gate = gate.get("gate", "")
		e.gate_text = String(gate.get("locked", Lang.t("Está fechado.")))
		world.add_child(e)
		var back := Marker2D.new()
		back.name = "From_" + id
		back.position = Grid.cell_to_world(to_cell(gate.get("back", [gate.cell[0], int(gate.cell[1]) + 1])))
		back.add_to_group("spawn_point")
		world.add_child(back)
