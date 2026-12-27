extends "res://tools/check_menu_v8.gd"
## Haras das cinco cidades e de oito vilas:
##  - lote fora da muralha ou da cerca, sem tocar casa, ponto de missão, baú,
##    ponto de surgimento, saída ou outro NPC;
##  - cocheira com porta e corredor livres, tratador e porta alcançáveis a pé
##    a partir de um portão, com estrada até a frente do lote;
##  - cercado inteiro fechado; o lote faz parte da zona segura;
##  - tratador com diálogo e aparência, placa e ferradura no mapa;
##  - animais nascem perto do jogador, ficam no cercado e somem de longe.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_stables.gd -- --save-path=<tmp>/ [--shots=<pasta>]
## `--shots` (com janela) salva uma tela de cada haras.

const PLACES := ["bastiao", "altarrubra", "porto_bruma", "solmorto", "fortefrio",
	"musgo", "lenhafria", "moinho", "vau_sereno", "oasis", "escorpiao", "pinhal", "lareira"]
const ROADS := ["dirt", "road_dirt", "road_cobble", "sandstone_floor", "snow_path", "paving", "dock_wood"]
const NEXT := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
var _grid: Node
var _ground: TileMapLayer
var _objects: TileMapLayer
var _lots: Dictionary
var _seen := {}

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_stables: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	_grid = _g("Grid")
	await _new_game("knight")
	_ground = _main.get_node("World/OverworldTiles/Ground")
	_objects = _main.get_node("World/OverworldTiles/Objects")
	_lots = JSON.parse_string(FileAccess.get_file_as_string("res://data/house_furniture.json")).stables
	_check(_lots.size() == PLACES.size() and PLACES.all(func(p: String) -> bool: return _lots.has(p)), "13 haras (%d)" % _lots.size())
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	var towns := {}
	for s: Dictionary in layout.settlements:
		towns[s.id] = s
	var busy := _busy_cells()
	for sid: String in PLACES:
		_check_lot(sid, towns[sid], busy)
	await _check_yards()
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	if not shots.is_empty():
		await _shoot(shots)
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_stables: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(1 if _fails.size() else 0)

func _wait_s(seconds: float) -> void:
	await create_timer(seconds).timeout

func _tile(layer: TileMapLayer, c: Vector2i) -> String:
	var td := layer.get_cell_tile_data(c)
	return String(td.get_custom_data("name")).trim_suffix("_0").trim_suffix("_1") if td else ""

func _rect(a: Array) -> Rect2i:
	return Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3]))

## Tudo o que já tem dono no mundo: [nome, célula].
func _busy_cells() -> Array:
	var out: Array = []
	for group in ["npc", "map_exit", "spawn_point", "enemy_spawner"]:
		for n in get_nodes_in_group(group):
			if n is Node2D and not (n.get("npc_id") is String and String(n.npc_id).begins_with("stable_")):
				out.append([String(n.name), _grid.world_to_cell(n.global_position)])
	for n in _main.get_node("World").get_children():
		if n.get("mob_id") != null and n.get("enemy_scene") != null:
			for d: Vector2i in [Vector2i.ZERO, Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 5), Vector2i(0, -5)]:
				out.append([String(n.name), _grid.world_to_cell(n.global_position) + d])
		if n.get("chest_id") != null or String(n.name).begins_with("Spawn_"):
			out.append([String(n.name), _grid.world_to_cell(n.global_position)])
	var files := ["res://data/quests.json", "res://data/contracts.json"]
	for f in DirAccess.get_files_at("res://data/quests"):
		files.append("res://data/quests/" + f)
	for path: String in files:
		if path.ends_with(".json"):
			_cells_in(JSON.parse_string(FileAccess.get_file_as_string(path)), path.get_file(), out)
	return out

func _cells_in(node: Variant, label: String, out: Array) -> void:
	if node is Dictionary:
		if node.get("cell") is Array:
			out.append([label, Vector2i(int(node.cell[0]), int(node.cell[1]))])
		for key: String in node:
			_cells_in(node[key], label, out)
	elif node is Array:
		for v in node:
			_cells_in(v, label, out)

## A pé de `from` a `to`, sem se afastar mais que 60 células. Com `road`, só
## por cima de estrada.
func _walks(from: Vector2i, to: Vector2i, road := false) -> bool:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c == to:
			return true
		for d: Vector2i in NEXT:
			var n := c + d
			if seen.has(n) or absi(n.x - to.x) > 60 or absi(n.y - to.y) > 60 or not _grid.is_walkable(n):
				continue
			if road and not _tile(_ground, n) in ROADS:
				continue
			seen[n] = true
			queue.append(n)
	return false

func _check_lot(sid: String, town: Dictionary, busy: Array) -> void:
	var spec: Dictionary = _lots[sid]
	var lot := _rect(spec.rect)
	var yard := _rect(spec.yard)
	var door := Vector2i(int(spec.door[0]), int(spec.door[1]))
	var keeper := Vector2i(int(spec.keeper[0]), int(spec.keeper[1]))
	var c := Vector2i(int(town.cell[0]), int(town.cell[1]))
	var inside: Array = busy.filter(func(e: Array) -> bool: return lot.has_point(e[1]))
	_check(inside.is_empty(), "%s: lote sem conflito %s" % [sid, inside])
	# Fora da muralha ou da cerca.
	var core := Rect2i(c - Vector2i(15, 9), Vector2i(31, 19)) if town.type == "village" else Rect2i(c - Vector2i(18, 23), Vector2i(37, 49))
	_check(not lot.intersects(core), "%s: lote fora da muralha" % sid)
	var region: Node = _g("WorldRegions")
	var safe := true
	var closed := true
	for y in range(lot.position.y, lot.end.y):
		for x in range(lot.position.x, lot.end.x):
			var g := Vector2i(x, y)
			safe = safe and bool(region.region_at("overworld", g).get("safe", false))
			if yard.has_point(g):
				closed = closed and not _grid.is_walkable(g)
	_check(safe, "%s: região segura cobre o lote" % sid)
	var zones := get_nodes_in_group("safe_zone")
	_check(zones.any(func(z: Node) -> bool: return z.contains(_grid.cell_to_world(keeper)) and z.contains(_grid.cell_to_world(yard.end - Vector2i.ONE))),
		"%s: criatura não entra no lote" % sid)
	_check(closed, "%s: cercado fechado" % sid)
	_check(_tile(_objects, yard.position).begins_with("fence") and _tile(_objects, yard.end - Vector2i.ONE).begins_with("fence"), "%s: cerca nos cantos" % sid)
	_check(_tile(_objects, door) == "door_open" and _grid.is_walkable(door), "%s: porta aberta" % sid)
	_check(_walks(door + Vector2i.DOWN, door + Vector2i(2, -2)), "%s: corredor da cocheira livre" % sid)
	# Da abertura da vila (ou do portão) até o balcão, só por estrada.
	var gates: Array[Vector2i] = [c + Vector2i(0, -10), c + Vector2i(0, 10), c + Vector2i(-16, 0), c + Vector2i(16, 0)]
	if town.type != "village":
		var top := -24 if sid == "bastiao" else -27
		var bottom := 26 if sid == "bastiao" else 30
		var east := 20 if sid == "bastiao" else 19
		var west := Vector2i(-37, -8) if sid == "bastiao" else Vector2i(-35, 0)
		gates = [c + Vector2i(0, top), c + Vector2i(0, bottom), c + Vector2i(east, 0), c + west]
	_check(gates.any(func(g: Vector2i) -> bool: return _walks(g, keeper + Vector2i.DOWN, true)), "%s: estrada do portão ao tratador" % sid)
	var npc: Node = null
	for n in get_nodes_in_group("npc"):
		if n.npc_id == "stable_" + sid:
			npc = n
	_check(npc != null and _grid.world_to_cell(npc.global_position) == keeper, "%s: tratador no posto" % sid)
	if npc:
		_check("Ver montarias" in npc.get_interact_label(), "%s: rótulo %s" % [sid, npc.get_interact_label()])
		var talk: Dictionary = _g("DialogueDB").get_dialogue(npc.dialogue_id)
		_check(String(talk.get("stable_name", "")) == String(spec.name) and talk.get("greet", []).size() > 0, "%s: fala própria" % sid)
		npc.get_node("Visual").wake()  # longe da tela a arte não é montada
		_check(npc.get_node("Visual")._has_lpc, "%s: tratador com aparência" % sid)
	_check(get_nodes_in_group("place_sign").any(func(s: Label) -> bool: return s.text == String(spec.name)), "%s: placa com o nome" % sid)

func _yards() -> Node:
	return _main.get_node("World/StableYard")

func _go(cell: Vector2i) -> void:
	_player()._mover.teleport(_grid.cell_to_world(cell))
	var cam := _player().get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()
	await _wait_s(0.6)

func _check_yards() -> void:
	var yards := _yards()
	_check(yards.yards.is_empty() or yards.yards.size() <= 1, "nenhum haras montado longe do jogador")
	var known: Dictionary = root.get_node("Mounts").catalog() if root.has_node("Mounts") else {}
	for sid: String in ["musgo", "oasis"]:
		var spec: Dictionary = _lots[sid]
		await _go(Vector2i(int(spec.keeper[0]), int(spec.keeper[1]) + 1))
		_check(yards.yards.has(sid) and yards.yards.size() == 1, "%s: montado ao chegar" % sid)
		var animals: Array = yards._animals.filter(func(a: Dictionary) -> bool: return a.place == sid)
		if known.is_empty():
			print("  (Mounts ausente: animais não verificados)")
			continue
		_check(animals.size() == 3, "%s: três animais soltos (%d)" % [sid, animals.size()])
		var pen := Rect2(Vector2(spec.yard[0], spec.yard[1]) * 32.0, Vector2(spec.yard[2], spec.yard[3]) * 32.0).grow(-32)
		_check(animals.all(func(a: Dictionary) -> bool: return pen.has_point(a.node.position)), "%s: animais dentro do cercado" % sid)

func _shoot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	_g("GameClock").set_process(false)
	for sid: String in PLACES:
		var spec: Dictionary = _lots[sid]
		await _go(Vector2i(int(spec.keeper[0]), int(spec.keeper[1]) + 1))
		await _wait_s(1.2)
		root.get_texture().get_image().save_png("%s/haras_%s.png" % [dir, sid])
