extends "res://tools/check_save_menu.gd"
## As cidades ampliadas: um vendedor por ofício, gente do comércio e das
## histórias sob um teto, palácio livre, prédios alcançáveis, distâncias entre
## as cidades e a conversão dos saves do mapa menor.
## Godot --headless --path . --script res://tools/check_cities_v8.gd -- --save-path=<pasta temporária>/

const TRADES := ["armas", "armaduras", "pocoes", "magia", "couro", "carpintaria", "banco", "guilda"]
const USES := ["templo", "tribunal", "quartel", "masmorra", "inn", "home"]
const PALACE := Rect2i(-43, -35, 23, 16)
## Miolo do salão. Encostado nas paredes pode haver mobília.
const HALL := Rect2i(-41, -33, 19, 12)
## Quem trabalha na rua: guardas, cocheiros, barqueiros e tratadores.
const STREET := ["guard", "cocheir", "barqueir", "vigia", "cameleiro", "trenzeira", "porteiro", "haras"]
## Ligações que não podiam encolher (células de muro a muro no mapa antigo).
const APART := {["bastiao", "altarrubra"]: 277, ["bastiao", "solmorto"]: 254, ["bastiao", "fortefrio"]: 280, ["altarrubra", "porto_bruma"]: 286}
const CITY := Rect2i(-46, -38, 85, 74)
var ok := 0
var grid: Node

func _expect(cond: bool, text: String) -> void:
	if cond:
		ok += 1
	else:
		failures += 1
		print("FALHOU: ", text)

func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _v(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

func _run() -> void:
	if not _prepare():
		return
	grid = root.get_node("Grid")
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames()
	var layout := _json("res://data/world_layout.json")
	var buildings: Array = _json("res://data/house_furniture.json").buildings
	var centers := {}
	for s: Dictionary in layout.settlements:
		if s.type in ["city", "port"]:
			centers[s.id] = _v(s.cell)
	_expect(centers.size() == 5, "cinco cidades")
	for sid: String in centers:
		_city(sid, centers[sid], buildings.filter(func(b: Dictionary) -> bool: return b.place == sid))
	for pair: Array in APART:
		var gap := _gap(centers[pair[0]], centers[pair[1]])
		_expect(gap >= APART[pair], "%s–%s: %d células, eram %d" % [pair[0], pair[1], gap, APART[pair]])
	_saves(centers, _json("res://data/house_furniture.json").houses)
	print("check_cities_v8: %d ok, %d falha(s)" % [ok, failures])
	quit(1 if failures else 0)

## Células a andar entre as muralhas, na horizontal mais na vertical.
func _gap(a: Vector2i, b: Vector2i) -> int:
	var gap := 0
	for k in 2:
		gap += maxi(0, absi(a[k] - b[k]) - CITY.size[k] + 1)
	return gap

func _city(sid: String, center: Vector2i, buildings: Array) -> void:
	var by_use := {}
	for b: Dictionary in buildings:
		if b.has("use"):
			_expect(not by_use.has(b.use), "%s: dois prédios de %s" % [sid, b.use])
			by_use[b.use] = Rect2i(_v(b.origin), _v(b.size))
			var door := _v(b.door)
			var path: Array = grid.find_path(center, door + Vector2i.UP, null, true)
			_expect(not path.is_empty() and path.back() == door + Vector2i.UP, "%s: %s sem caminho da praça" % [sid, b.use])
	for use: String in TRADES + USES:
		_expect(by_use.has(use), "%s: falta %s" % [sid, use])
	var inside := {}
	var ambient := RegEx.create_from_string("_(watch|patrol|runner|grower|baker)_\\d+$")
	var city := Rect2i(CITY.position + center, CITY.size)
	for npc: Node2D in get_nodes_in_group("npc"):
		var cell: Vector2i = grid.world_to_cell(npc.global_position)
		var id := String(npc.get("npc_id")) if npc.get("npc_id") != null else ""
		if id.is_empty() or not city.has_point(cell) or npc.scene_file_path.is_empty():
			continue
		var home := ""
		for use: String in by_use:
			if by_use[use].has_point(cell):
				home = use
		if Rect2i(PALACE.position + center, PALACE.size).has_point(cell):
			home = "palácio"
		if home.is_empty():
			var street: bool = ambient.search(id) != null or STREET.any(func(part: String) -> bool: return id.contains(part))
			_expect(street, "%s: %s na rua, em %s da praça" % [sid, id, cell - center])
		elif home in TRADES and home != "guilda":
			inside[home] = inside.get(home, []) + [id]
	for trade: String in TRADES:
		if trade != "guilda":
			_expect(inside.get(trade, []).size() == 1, "%s: %s atende com %s" % [sid, trade, inside.get(trade, [])])
	var objects: TileMapLayer = current_scene.find_child("Objects", true, false)
	for y in range(city.position.y, city.end.y):
		for x in range(city.position.x, city.end.x):
			var data := objects.get_cell_tile_data(Vector2i(x, y))
			var tile := String(data.get_custom_data("name")) if data and data.has_custom_data("name") else ""
			_expect(tile != "market_stall", "%s: barraca em %s" % [sid, Vector2i(x, y)])
			if data and HALL.has_point(Vector2i(x, y) - center):
				_expect(data.get_collision_polygons_count(0) == 0, "%s: pilastra ou obstáculo no salão, em %s" % [sid, Vector2i(x, y) - center])

## Um save da versão 7 no mapa antigo cai no mesmo lugar do novo.
func _saves(centers: Dictionary, houses: Dictionary) -> void:
	var saves := root.get_node("SaveSystem")
	var table := _json("res://data/geography_v7.json")
	for a: Dictionary in table.anchors:
		if not centers.has(a.id):
			continue
		var old := _v(a.old)
		var home := _v(houses[a.id].interior)
		var before := home - _v(table.homes[a.id])
		var data := {"version": 7, "world": {"map_id": "overworld"}, "player": {"position": [old.x * 32 + 16, old.y * 32 + 16]},
			"housing": {"owned": {a.id: {"furniture": [{"item": "furn_chair_" + String(a.id), "cell": [before.x + 1, before.y + 2]}]}}}}
		var out: Dictionary = saves.migrate(data)
		var to := Vector2i((Vector2(out.player.position[0], out.player.position[1]) / 32.0).floor())
		_expect(to == centers[a.id] and bool(out.get("_world_moved", false)), "%s: save v7 vai para %s, praça em %s" % [a.id, to, centers[a.id]])
		_expect(_v(out.housing.owned[a.id].furniture[0].cell) == home + Vector2i(1, 2), "%s: móvel da casa andou com ela" % a.id)
	var cave: Dictionary = saves.migrate({"version": 7, "world": {"map_id": "cave"}, "player": {"position": [48, 80]}})
	_expect(cave.player.position == [48, 80], "masmorra não muda de lugar")
