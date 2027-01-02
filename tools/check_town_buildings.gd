extends "res://tools/check_menu_v8.gd"
## Bairro do sul das cinco cidades com corte e mobília do mundo:
##  - estalagem, casa à venda (vazia) e carpintaria acessíveis da praça e do
##    portão novo, com portas livres e NPCs no lugar;
##  - toda construção mobiliada com o chão livre ligado à porta;
##  - móvel nunca em cima de NPC, porta ou baú, e sólido onde deve ser;
##  - arte das plantas grandes, zona segura, pontos de luz e de dormir.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_town_buildings.gd -- --save-path=<tmp>/

const SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const BUILDER := "res://tools/build_overworld.gd"
var _grid: Node
var _ground: TileMapLayer
var _objects: TileMapLayer
var _data: Dictionary
var _npcs := {}
var _reach := {}
var _art: Script

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_town_buildings: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_grid = _g("Grid")
	_art = load("res://scripts/world/furniture_art.gd")
	await _new_game("knight")
	# Sem a regência: Agnes passa por ela sentada no banquinho da cela.
	_g("Story").legacy_crown = true
	_g("Story").touch(true)
	await _wait(3)
	var tiles := _main.get_node("World/OverworldTiles")
	_ground = tiles.get_node("Ground")
	_objects = tiles.get_node("Objects")
	_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/house_furniture.json"))
	for n: Node2D in get_nodes_in_group("npc"):
		if not n.has_meta("resident"):
			_npcs[n.npc_id] = _grid.world_to_cell(n.global_position)
	_flood()
	_check_data()
	_check_lots()
	_check_furniture()
	_check_interiors()
	_check_lights()
	await _check_beds()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_town_buildings: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(1 if _fails.size() else 0)

func _v(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

func _name(layer: TileMapLayer, cell: Vector2i) -> String:
	var td := layer.get_cell_tile_data(cell)
	return String(td.get_custom_data("name")) if td else ""

## Tudo o que se alcança a pé a partir da praça do Bastião.
func _flood() -> void:
	var rect: Rect2i = _grid.get_rect()
	var walk: PackedByteArray = _grid._walk
	var w := rect.size.x
	var seen := PackedByteArray()
	seen.resize(walk.size())
	var start := (1 - rect.position.y) * w + 1 - rect.position.x
	var queue := PackedInt32Array([start])
	seen[start] = 1
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		for j: int in [i - w, i + w, i - 1, i + 1]:
			if j >= 0 and j < seen.size() and seen[j] == 0 and walk[j] == 1:
				seen[j] = 1
				queue.append(j)
	_reach = {"rect": rect, "seen": seen}

func _reached(c: Vector2i) -> bool:
	var rect: Rect2i = _reach.rect
	return rect.has_point(c) and _reach.seen[(c.y - rect.position.y) * rect.size.x + c.x - rect.position.x] == 1

func _beside(c: Vector2i) -> bool:
	return SIDES.any(func(d): return _reached(c + d))

func _walks(from: Vector2i, to: Vector2i) -> bool:
	var path: Array = _grid.find_path(from, to, null, true)
	return not path.is_empty() and path.back() == to

# ------------------------------------------------------------------ dados

func _check_data() -> void:
	for f: Dictionary in _data.furniture:
		var info: Dictionary = _art.info(f.kind)
		_check(not info.is_empty() and f.style in _art.styles() and f.facing in info.faces, "móvel conhecido %s" % f)
	var gen: Dictionary = load("res://tools/build_overworld.gd").get_script_constant_map()["FURNITURE"]
	for kind: String in gen:
		var info: Dictionary = _art.info(kind)
		_check(info.size == Vector2i(gen[kind][0], gen[kind][1]) and info.solid == gen[kind][2], "catálogo do gerador: %s" % kind)

# ------------------------------------------------------------------ bairro

func _check_lots() -> void:
	var housing := _g("Housing")
	var regions := _g("WorldRegions")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	var relief: Node = get_first_node_in_group("overworld_relief")
	_check(relief._lots.filter(func(b: Dictionary) -> bool: return b.kind != "stable").size() == 5 * 21 + 17 and relief._large_tex != null, "21 prédios por cidade e 17 tavernas com arte")
	for s: Dictionary in layout.settlements:
		if not s.type in ["city", "port"]:
			continue
		var city := String(s.id)
		var c := _v(s.cell)
		var plaza: Vector2i = _grid.nearest_free(c, null, 6)
		var gen: Dictionary = load(BUILDER).get_script_constant_map()
		var bounds: Rect2i = gen.CITY_RECT
		for y in [bounds.position.y, bounds.end.y - 1]:
			for x in [-1, 0, 1]:
				_check(_reached(c + Vector2i(x, y)), "%s: portão livre em %s" % [city, Vector2i(x, y)])
		for x in [bounds.position.x, bounds.end.x - 1]:
			for y in [-1, 0, 1]:
				_check(_reached(c + Vector2i(x, y)), "%s: portão livre em %s" % [city, Vector2i(x, y)])
		for y in range(bounds.position.y, bounds.end.y, 6):
			for x in range(bounds.position.x, bounds.end.x, 6):
				_check(regions.is_safe(regions.region_at("overworld", c + Vector2i(x, y))), "%s: cidade na zona segura" % city)
		var lots := {}
		for b: Dictionary in _data.buildings:
			if b.place == city and b.has("use"):
				lots[b.use] = b
		_check(lots.size() == gen.LOTS.size(), "%s: um prédio por uso" % city)
		for use: String in gen.LOTS:
			var plan: Array = gen.PLANS[gen.LOTS[use][0]]
			var size: Vector2i = plan[0]
			var b: Dictionary = lots[use]
			var origin := _v(b.origin)
			var door := _v(b.door)
			_check(origin == c + gen.LOTS[use][1] and _v(b.size) == size and door - origin == plan[1], "%s: planta %s" % [city, use])
			_check(_name(_objects, door) == "door_open", "%s: porta de %s" % [city, use])
			_check(_walks(plaza, door + Vector2i.UP), "%s: %s acessível da praça" % [city, use])
			for y in size.y:
				for x in size.x:
					var g := Vector2i(x, y)
					var solid: bool = x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1
					for w: Array in plan[2]:
						var along: int = x if w[0] == "x" else y
						solid = solid or ((y if w[0] == "x" else x) == w[1] and along >= w[2] and along <= w[3] and not along in w[4])
					# A porta do templo tem duas casas de largura.
					var entry: bool = g == plan[1] or use == "templo" and g == plan[1] + Vector2i.RIGHT
					_check(_name(_ground, origin + g).begins_with("wood_") != (solid and not entry), "%s: parede de %s em %s" % [city, use, g])
		# Casa à venda: vazia, com placa ao lado da porta.
		var house: Dictionary = housing.house(city)
		_check(house.interior.size == Vector2i(6, 5) and house.door == _v(lots.home.door), "%s: lote da casa" % city)
		for y in house.interior.size.y:
			for x in house.interior.size.x:
				var g: Vector2i = house.interior.position + Vector2i(x, y)
				_check(_reached(g) and _name(_objects, g).is_empty(), "%s: casa vazia em %s" % [city, g])
		_check(_name(_objects, house.sign) == "signpost" and _grid.cell_distance(house.sign, house.door) <= 2 and _beside(house.sign), "%s: placa de venda" % city)
		# Estalagem: três camas com um lado livre.
		var inn: Dictionary = housing.inn(city)
		_check(inn.rect == Rect2i(_v(lots.inn.origin), _v(lots.inn.size)) and inn.beds.size() == 3, "%s: três camas" % city)
		for bed: Vector2i in inn.beds:
			_check(housing.inn_at(bed) == city and not _reached(bed) and _beside(bed), "%s: cama %s alcançável" % [city, bed])
		var places := {"inn_keeper_": "inn", "inn_trader_": "inn", "market_carpintaria_": "carpintaria"}
		for id: String in places:
			var at: Vector2i = _npcs.get(id + city, Vector2i(-9999, 0))
			var lot := Rect2i(_v(lots[places[id]].origin), _v(lots[places[id]].size))
			_check(lot.has_point(at) and _beside(at), "%s: %s no lugar (%s)" % [city, id, at])
			# A conversa pede até 48 px: célula vizinha, inclusive na diagonal.
			_check(_grid.nearest_free(at + Vector2i.DOWN, null, 1) != at, "%s: %s com espaço para conversar" % [city, id])

# ------------------------------------------------------------------ mobília

func _check_furniture() -> void:
	var chests := {}
	for c: Node2D in get_nodes_in_group("chest"):
		chests[_grid.world_to_cell(c.global_position)] = true
	var people := {}
	for id: String in _npcs:
		people[_npcs[id]] = id
	var owner := {}
	var facing := {"s": Vector2i.DOWN, "n": Vector2i.UP, "e": Vector2i.RIGHT, "w": Vector2i.LEFT}
	for f: Dictionary in _data.furniture:
		var cells: Array = _art.cells(f.kind, _v(f.cell), f.facing)
		var solid: bool = _art.info(f.kind).solid
		var near := false
		for g: Vector2i in cells:
			_check(not people.has(g), "%s em cima de %s" % [f, people.get(g, "")])
			_check(_name(_objects, g) != "door_open" and not chests.has(g), "%s em cima de porta ou baú" % f)
			_check(not owner.has(g), "%s e %s na mesma célula" % [f, owner.get(g, "")])
			owner[g] = f.kind
			_check(_grid.is_walkable(g) != solid, "%s: passagem %s" % [f, g])
			near = near or _beside(g)
			for d in SIDES:
				# Soleira por dentro e por fora.
				_check(not solid or _name(_objects, g + d) != "door_open" or not _reached(g + d) or _door_side(g, g + d), "%s na frente da porta" % f)
		_check(near, "%s alcançável" % f)
	for id: String in _npcs:
		if id.begins_with("rank_"):
			var counter: Vector2i = _npcs[id] + Vector2i.DOWN
			_check(not owner.has(counter) and _reached(counter), "Atendimento livre em " + id)
	print("  móveis conferidos: %d" % _data.furniture.size())

## Verdadeiro se `cell` é a parede ao lado da porta, e não a passagem.
func _door_side(cell: Vector2i, door: Vector2i) -> bool:
	return not get_first_node_in_group("overworld_relief").passage_cells().has(cell)

func _check_interiors() -> void:
	var relief: Node = get_first_node_in_group("overworld_relief")
	var furnished := 0
	# Peças de missão e de leitura também ocupam o chão: são sólidas e se usam do lado.
	var props := {}
	for point: Node2D in get_nodes_in_group("quest_point"):
		props[_grid.world_to_cell(point.global_position)] = true
	for door: Vector2i in relief._doors:
		var normal: Vector2i = relief._doors[door]
		for cell in [door - normal, door, door + normal]:
			_check(_reached(cell), "porta %s livre em %s" % [door, cell])
		var seen := {door: true}
		var queue: Array[Vector2i] = [door - normal]
		var pieces := 0
		var closed: Array[Vector2i] = []
		while not queue.is_empty():
			var g: Vector2i = queue.pop_back()
			if seen.has(g) or not _name(_ground, g).begins_with("wood_"):
				continue
			seen[g] = true
			if not _name(_objects, g).is_empty():
				pieces += 1
			elif not _reached(g) and not _npcs.values().has(g) and not props.has(g):
				closed.append(g)
			for d: Vector2i in SIDES:
				queue.append(g + d)
		_check(closed.is_empty(), "casa da porta %s com chão fechado em %s" % [door, closed])
		furnished += 1 if pieces > 0 else 0
	# Os 13 haras têm chão de terra e a mobília é do StableYard (check_stables).
	_check(furnished == relief._doors.size() - 5 - 13, "toda construção mobiliada, menos as cinco à venda e os haras (%d de %d)" % [furnished, relief._doors.size()])

func _check_lights() -> void:
	var relief: Node = get_first_node_in_group("overworld_relief")
	for city: String in _data.inns:
		var r: Array = _data.inns[city].rect
		var area := Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))
		var lights: Array = relief.light_points(area)
		# Só a fachada sul aparece: a parede leste não tem janela acesa.
		_check(lights.size() >= 7 and lights.size() <= 30, "%s: %d luzes na estalagem" % [city, lights.size()])
		for l: Dictionary in lights:
			_check(area.has_point(_grid.world_to_cell(l.pos)) and l.radius > 0.0 and l.color is Color, "%s: luz %s" % [city, l])

## Ponto de dormir em cada cama perto da tela, e só nelas.
func _check_beds() -> void:
	var housing := _g("Housing")
	for city: String in _data.inns:
		var inn: Dictionary = housing.inn(city)
		_player().global_position = _grid.cell_to_world(inn.rect.position + Vector2i(6, 8))
		await _wait(4)
		var cells := get_nodes_in_group("bed").map(func(b): return b.cell)
		_check(inn.beds.all(func(c): return cells.count(c) == 1), "%s: ponto de dormir nas camas %s" % [city, cells])
		_check(cells.size() <= 40, "%s: %d camas com nó" % [city, cells.size()])
		for bed: Node2D in get_nodes_in_group("bed"):
			var near: Vector2i = bed.cell + Vector2i(0, 1)
			var free := false
			for y in range(-1, 3):
				for x in range(-1, 3):
					var g: Vector2i = near + Vector2i(x, y - 1)
					free = free or (_reached(g) and _grid.cell_to_world(g).distance_to(bed.global_position) <= bed.interact_range)
			_check(free, "%s: cama %s ao alcance de quem está em pé" % [city, bed.cell])
	var stranger: Array = _data.furniture.filter(func(f): return f.kind == "bed" and housing.inn_at(_v(f.cell)).is_empty())
	_check("dono" in housing.bed_refusal(_v(stranger[0].cell)), "cama alheia recusa")
