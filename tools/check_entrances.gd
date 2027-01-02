extends SceneTree
## Entradas: a passagem vale pela célula do chão, sem degrau falso, e cada saída de mapa chega num lugar livre.
## Uso: godot --headless --path . --script res://tools/check_entrances.gd -- --save-path=<pasta>/
var _bad := 0
var _ok := 0
var _kinds := {}
var grid: Node
## Carregado depois dos autoloads, de que depende.
var finale_map: GDScript

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, kind: String, text: String) -> void:
	if ok:
		_ok += 1
		return
	_bad += 1
	_kinds[kind] = _kinds.get(kind, 0) + 1
	if _kinds[kind] <= 400:
		print("FALHOU: [%s] %s" % [kind, text])

func _run() -> void:
	grid = root.get_node("Grid")
	finale_map = load("res://scripts/world/finale_map.gd")
	var world := (load("res://scenes/world/world_overworld.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var relief := get_first_node_in_group("overworld_relief")
	var doors := _entrances(relief)
	_buildings(relief, doors)
	await _crossing(world, doors)
	var exits := {"overworld": _triggers(world, "overworld", doors)}
	world.free()
	await process_frame
	var maps: Dictionary = root.get_node("WorldManager").MAPS
	var ids: Array = maps.keys()
	ids.append_array(finale_map.all().keys())
	for id: String in ids:
		if exits.has(id) or id == "overworld":
			continue
		var map: Node = finale_map.build(id) if finale_map.has(id) else (load(maps[id]) as PackedScene).instantiate()
		root.add_child(map)
		await process_frame
		exits[id] = _triggers(map, id, [])
		map.free()
		await process_frame
	_links(exits)
	print("check_entrances: %d ok, %d falha(s), %d entradas, %d mapas %s" % [_ok, _bad, doors.size(), exits.size(), _kinds])
	quit(1 if _bad else 0)

func _entrances(relief: Node) -> Array:
	var out := []
	for origin: Vector2i in relief._houses:
		var plan := int(relief._houses[origin].position.x / 192)
		out.append({"kind": "house", "tile": origin + relief.ENTRIES[plan], "width": 1, "normal": relief.OUTWARD[plan],
			"rect": Rect2i(origin, Vector2i(relief._houses[origin].size / 32))})
	for lot: Dictionary in relief._lots:
		out.append({"kind": lot.kind, "tile": lot.door, "width": 2 if lot.kind == "temple" else 1, "normal": Vector2i.DOWN, "rect": lot.rect})
	return out

func _buildings(relief: Node, doors: Array) -> void:
	var seen := {}
	for d: Dictionary in doors:
		var name := "%s %s" % [d.kind, d.tile]
		var n: Vector2i = d.normal
		var side := Vector2i(absi(n.y), absi(n.x))
		_check(d.rect.has_point(d.tile) and not d.rect.has_point(d.tile + n), "sentido", name + " não fica na borda virada para fora")
		for i: int in d.width:
			var t: Vector2i = d.tile + side * i
			_check(not seen.has(t), "repetida", name)
			seen[t] = true
			for c: Vector2i in [t + n, t, t - n]:
				_check(grid.is_walkable(c), "bloqueio", "%s: célula %s" % [name, c])
			var way := [t + n, t, t - n]
			_check(grid.find_path(way[0], way[2], null, true) == way, "sentido", name + " não se atravessa em linha reta")
		_check(not grid.is_walkable(d.tile - side) and not grid.is_walkable(d.tile + side * d.width), "largura", name + " tem vão maior que a porta")
	for cell: Vector2i in relief._doors:
		_check(seen.has(cell), "sem dono", "porta %s sem construção" % cell)

## O desenho do jogador acompanha o corpo em toda a travessia, de 4 em 4 px.
func _crossing(world: Node, doors: Array) -> void:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	world.add_child(player)
	await process_frame
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var visual: Node = player.find_children("*", "CharacterVisual", true, false)[0]
	for d: Dictionary in doors:
		var center := Vector2(d.tile * 32) + Vector2(16, 16)
		var worst := Vector2.ZERO
		for step in range(-32, 33, 4):
			player.global_position = center + Vector2(d.normal) * step
			visual._process(0.0)
			var off: Vector2 = visual._rig.position - visual._rig_origin
			if off.length() > worst.length():
				worst = off
		_check(worst.length() < 0.01, "degrau falso", "%s %s desloca o desenho %s" % [d.kind, d.tile, worst])
	player.free()

func _triggers(map: Node, id: String, doors: Array) -> Dictionary:
	var out := {"exits": [], "spawns": {}}
	for s in get_nodes_in_group("spawn_point"):
		if map.is_ancestor_of(s):
			out.spawns[String(s.name)] = grid.world_to_cell(s.global_position)
			_check(grid.is_walkable(grid.world_to_cell(s.global_position)), "chegada presa", "%s/%s" % [id, s.name])
	for e in get_nodes_in_group("map_exit"):
		if not map.is_ancestor_of(e):
			continue
		var cell: Vector2i = grid.world_to_cell(e.global_position)
		var name := "%s/%s %s" % [id, e.name, cell]
		_check(grid.is_centered(e.global_position), "fora do centro", name)
		_check(e.area_size == Vector2(32, 32), "área maior que a célula", "%s %s" % [name, e.area_size])
		_check(grid.is_walkable(cell), "bloqueio", name)
		for other: Dictionary in out.exits:
			_check(other.cell != cell, "gatilho duplo", "%s e %s" % [name, other.name])
		for d: Dictionary in doors:
			_check(not (cell == d.tile or cell == d.tile + d.normal or cell == d.tile - d.normal), "gatilho na porta", "%s em %s" % [name, d.kind])
		for s: String in out.spawns:
			_check(out.spawns[s] != cell, "chegada sobre a saída", "%s e %s" % [name, s])
		out.exits.append({"cell": cell, "name": name, "to": e.target_map, "spawn": e.target_spawn})
	return out

func _links(all: Dictionary) -> void:
	for id: String in all:
		for e: Dictionary in all[id].exits:
			_check(all.has(e.to), "destino", "%s leva a %s, que não existe" % [e.name, e.to])
			if not all.has(e.to):
				continue
			_check(all[e.to].spawns.has(e.spawn), "destino", "%s: %s não tem %s" % [e.name, e.to, e.spawn])
			if not all[e.to].spawns.has(e.spawn):
				continue
			var at: Vector2i = all[e.to].spawns[e.spawn]
			var near := 9999
			for back: Dictionary in all[e.to].exits:
				if back.to == id:
					near = mini(near, maxi(absi(back.cell.x - at.x), absi(back.cell.y - at.y)))
			_check(near <= 5, "chegada longe", "%s chega em %s, a %d células da volta" % [e.name, at, near])
