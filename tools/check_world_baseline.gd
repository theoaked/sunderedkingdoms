extends "res://tools/check_menu_v8.gd"
## Diagnóstico sem mudar o mundo. Use uma pasta nova com --save-path e --baseline.
const LAYOUT := "res://data/world_layout.json"
const QUEST := "crow_satchel"
var report := {"settlements": {}, "exits": {}, "chests": {}, "stops": {}, "biomes": {},
	"spawns": {}, "routes": {}, "samples": {}, "fixtures": {}, "performance": {}}
var towns := {}
var safe_cells := {}
var roads := AStarGrid2D.new()
var output: String

func _run() -> void:
	var saves := _g("SaveSystem")
	output = saves.save_path.get_base_dir()
	if saves.is_default_path() or not "--baseline" in OS.get_cmdline_user_args() or not DirAccess.get_files_at(output).is_empty():
		printerr("Use --baseline e --save-path em uma pasta temporária nova e vazia.")
		quit(2)
		return
	var start := Time.get_ticks_usec()
	await _new_game("knight")
	report.performance.entry_ms = _ms(start)
	await _performance()
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	_catalogue(layout)
	_terrain()
	await _sample_active()
	_walk_routes()
	await _fixtures()
	_check(report.routes.size() == 13 and report.samples.size() == report.settlements.size()+report.camps.size()
		and report.fixtures.size() == 5 and report.performance.has("static_peak_bytes")
		and report.has("spawn_count"), "referência completa")
	if _fails.is_empty():
		var file := FileAccess.open(output.path_join("baseline.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(report,"\t",true)+"\n")
		file.close()
	print("check_world_baseline: %d ok, %d falhas" % [_oks, _fails.size()])
	_main.queue_free()
	await _wait(3)
	quit(0 if _fails.is_empty() else 1)

func _ms(start: int) -> float:
	return snappedf((Time.get_ticks_usec() - start) / 1000.0, 0.001)

func _xy(v: Vector2i) -> Array:
	return [v.x, v.y]

func _cell(n: Node2D) -> Vector2i:
	return _g("Grid").world_to_cell(n.global_position)

func _performance() -> void:
	var p: Dictionary = report.performance
	p.godot = Engine.get_version_info().string
	p.resolution = _xy(DisplayServer.window_get_size())
	p.gpu = RenderingServer.get_video_adapter_name()
	p.renderer = RenderingServer.get_current_rendering_method()
	p.physics_hz = Engine.physics_ticks_per_second
	p.vsync = DisplayServer.window_get_vsync_mode()
	var rendered := DisplayServer.get_name() != "headless"
	await _wait(45)
	var times: Array[float] = []
	for i in 120:
		var start := Time.get_ticks_usec()
		await process_frame
		times.append(_ms(start))
	times.sort()
	p.frame_median_ms = times[60]
	p.frame_p95_ms = times[113]
	p.frame_mean_ms = snappedf(times.reduce(func(a,b): return a+b,0.0)/120.0,0.001)
	p.static_bytes = OS.get_static_memory_usage()
	p.video_bytes = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	p.map_open_ms = []
	for i in 3:
		await process_frame
		var start := Time.get_ticks_usec()
		_menu().open_tab("map")
		if rendered:
			await RenderingServer.frame_post_draw
		else:
			await process_frame
		p.map_open_ms.append(_ms(start))
		_check(_main.get_node("HUD/WorldMap").is_open(), "mapa aberto")
		await _wait(3)
		_menu().close()
		await _wait(5)
	p.static_peak_bytes = OS.get_static_memory_peak_usage()
	print(p)

func _catalogue(layout: Dictionary) -> void:
	var TravelData = load("res://scripts/world/travel.gd")
	var grid := _g("Grid")
	var bounds: Rect2i = grid.get_rect()
	report.seed = int(layout.seed)
	report.origin = _xy(bounds.position)
	report.size = _xy(bounds.size)
	report.tile_px = grid.TILE
	_check(bounds.size == Vector2i(layout.size[0],layout.size[1]) and bounds.position == Vector2i(layout.origin[0],layout.origin[1]), "limites do mundo")
	for place in layout.settlements:
		towns[place.id] = Vector2i(place.cell[0],place.cell[1])
		report.settlements[place.id] = {"cell": place.cell,"type": place.type,"name": place.name}
	report.camps = {}
	for camp in layout.camps:
		report.camps[camp.id] = camp.cell
	report.field_npcs = {}
	for npc in layout.field_npcs:
		report.field_npcs[npc.id] = _xy(_cell(_g("WorldManager").get_current_map().get_node("NPC_" + npc.id)))
	for exit_node in get_nodes_in_group("map_exit"):
		report.exits[exit_node.target_map] = _xy(_cell(exit_node))
	for chest in get_nodes_in_group("chest"):
		report.chests[chest.chest_id] = _xy(_cell(chest))
	for net in ["cart","boat"]:
		for id in layout.travel[net].stops:
			var npc: Node2D = TravelData.stop_npc(self,net,id)
			var arrival: Vector2i = TravelData.stop_cell(self,net,id)
			_check(npc != null and grid.is_walkable(arrival), "parada " + id)
			var fares := {}
			for opt in TravelData.options(self,net,id):
				fares[opt.id] = opt.price
			report.stops[net+"/"+id] = {"npc":npc.npc_id,"cell":_xy(_cell(npc)),"arrival":_xy(arrival),"fares":fares}
	_check(report.exits.size() == layout.dungeons.size()+2, "entradas de mapas")
	_check(report.chests.size() == 25 and report.stops.size() == 8,"baús e viagens")
	report.spawn_cells = {}
	for sp in get_nodes_in_group("enemy_spawner"):
		if not report.spawn_cells.has(sp.mob_id):
			report.spawn_cells[sp.mob_id] = []
		report.spawn_cells[sp.mob_id].append(_xy(_cell(sp)))
		report.spawns[sp.mob_id] = report.spawns.get(sp.mob_id,0)+1
	report.spawn_count = get_nodes_in_group("enemy_spawner").size()

func _terrain() -> void:
	var grid := _g("Grid")
	var wr := _g("WorldRegions")
	var ground: TileMapLayer = _g("WorldManager").get_current_map().get_ground()
	var bounds: Rect2i = grid.get_rect()
	roads.region = bounds
	roads.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	roads.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	roads.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	roads.update()
	var total := 0
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var c := Vector2i(x,y)
			var region: Dictionary = wr.region_at("overworld",c)
			var biome: String = wr.biome(region)
			if not report.biomes.has(biome):
				report.biomes[biome] = {"total":0,"walkable":0,"safe":0,"walkable_outside":0,"water":0,"mountains":0,"spawns":{}}
			var b: Dictionary = report.biomes[biome]
			var tile: String = ground.get_cell_tile_data(c).get_custom_data("name")
			var safe: bool = wr.is_safe(region)
			b.total += 1
			total += 1
			if safe:
				b.safe += 1
				safe_cells[c] = true
			if tile.contains("water") or tile.begins_with("sea_"):
				b.water += 1
			if tile == "mountain_wall":
				b.mountains += 1
			if not grid.is_walkable(c):
				roads.set_point_solid(c)
				continue
			b.walkable += 1
			if not safe:
				b.walkable_outside += 1
				if not _road(tile):
					roads.set_point_weight_scale(c,25.0)
	for sp in get_nodes_in_group("enemy_spawner"):
		var key: String = wr.biome(wr.region_at("overworld",_cell(sp)))
		var counts: Dictionary = report.biomes[key].spawns
		counts[sp.mob_id] = counts.get(sp.mob_id,0)+1
	_check(total == bounds.get_area(),"cobertura do mapa")
	print("Terreno contabilizado: ",total)

func _road(tile: String) -> bool:
	return tile.begins_with("dirt_") or tile.begins_with("road_") or tile.begins_with("dock_wood") or tile.begins_with("paving") or tile in ["sandstone_floor","snow_path"]

func _jump(cell: Vector2i) -> void:
	_player().global_position = _g("Grid").cell_to_world(cell)
	_player().grid_sync()
	root.get_camera_2d().reset_smoothing()

func _sample_active() -> void:
	var debug = load("res://scripts/globals/debug_mode.gd")
	debug.godmode = true
	var spawner_class = load("res://scripts/world/enemy_spawner.gd")
	var sites := towns.duplicate()
	for id in report.camps:
		var c: Array = report.camps[id]
		sites[id] = Vector2i(c[0],c[1]) + Vector2i.DOWN
	for id in sites:
		_jump(sites[id])
		for sp in get_nodes_in_group("enemy_spawner"):
			sp.update_activity()
		await _wait(3)
		report.samples[id] = {"cell":_xy(_cell(_player())),"active":spawner_class.count_active(self)}
	debug.godmode = false

func _walk_routes() -> void:
	# Simula os passos em tempo de jogo. Sem combate, espera ou ocupação dinâmica.
	paused = true
	var grid := _g("Grid")
	for enemy in get_nodes_in_group("enemy"):
		grid.release_all(enemy)
	var cities := ["bastiao","altarrubra","porto_bruma","solmorto","fortefrio"]
	for i in cities.size():
		for j in range(i+1,cities.size()):
			_route(cities[i],cities[j])
	towns.dg_forte = Vector2i(report.exits.dg_forte[0],report.exits.dg_forte[1])
	_route("bastiao","musgo")
	_route("solmorto","duna")
	_route("duna","dg_forte")
	_jump(towns.bastiao)
	paused = false

func _route(a: String, b: String) -> void:
	var grid := _g("Grid")
	var path := roads.get_id_path(towns[a],towns[b])
	var key := a + "/" + b
	_check(not path.is_empty(),"caminho " + key)
	if path.is_empty():
		return
	_jump(path[0])
	var p := _player()
	var mover = p._mover
	var speed: float = p.get_move_speed()
	var dt := 1.0 / Engine.physics_ticks_per_second
	var ticks := 0
	var left := 0.0
	var off := 0
	for i in range(1,path.size()):
		if roads.get_point_weight_scale(path[i]) > 1.0:
			off += 1
		if not mover.try_step(path[i]-path[i-1],speed):
			_check(false,"passo %s em %s" % [key,path[i]])
			return
		if left > 0:
			mover.tick(left)
		while mover.moving:
			left = mover.tick(dt)
			ticks += 1
	_check(_cell(p) == path.back(),"chegada " + key)
	report.routes[key] = {"tiles":path.size()-1,"off_road":off,"seconds":snappedf(ticks*dt,0.001),"px_s":speed}
	# A última célula segura antes da saída e a primeira no destino.
	var first := 0
	var last := path.size()-1
	while first < last and safe_cells.has(path[first+1]):
		first += 1
	while last > first and safe_cells.has(path[last-1]):
		last -= 1
	_check(last > first, "trecho externo " + key)
	report.routes[key].departure = _xy(path[first])
	report.routes[key].arrival = _xy(path[last])
	report.routes[key].between_tiles = last - first
	print(key," ",report.routes[key])

func _fixtures() -> void:
	var saves := _g("SaveSystem")
	var fog := _g("MapFog")
	var wm := _g("WorldManager")
	var logbook := _g("QuestLog")
	var inv := _player().get_node("Inventory")
	report.save_version = saves.SAVE_VERSION
	fog.reset()
	_jump(towns.bastiao)
	fog.reveal("overworld",towns.bastiao)
	inv.add_item("gold_coin",45000)
	for i in 4:
		_check(inv.expand_bag(),"compra")
	await _fixture("praca_60",60,"not_started")
	var office: Node2D = wm.get_current_map().get_node("NPC_market_couro_bastiao")
	_jump(_cell(office) + Vector2i.DOWN)
	for i in 2:
		_check(inv.expand_bag(),"compra")
	await _fixture("oficina_80",80,"not_started")
	for stop in report.stops.values():
		fog.reveal("overworld",Vector2i(stop.arrival[0],stop.arrival[1]))
	for id in towns:
		if report.settlements.has(id):
			fog.reveal("overworld",towns[id])
	_check(logbook.start_quest(QUEST),"aceite da missão")
	_jump(load("res://scripts/world/geography.gd").to_new(Vector2i(54,-46)))
	var cell := _cell(_player())
	_check(not _g("WorldRegions").is_safe(_g("WorldRegions").region_at("overworld",cell)),"campo")
	await _fixture("campo_80_ativa",80,"active")
	wm.load_map_now("dg_forte")
	await _wait(5)
	inv.add_item("folded_satchel",1)
	await _fixture("forte_80_bolsa",80,"completable")
	wm.load_map_now("overworld")
	await _wait(5)
	_jump(_cell(wm.get_current_map().get_node("NPC_market_couro_duna")) + Vector2i.DOWN)
	_check(logbook.complete_quest(QUEST),"entrega")
	await _fixture("oficina_100_concluida",100,"completed")

func _fixture(id: String, capacity: int, status: String) -> void:
	var saves := _g("SaveSystem")
	var wm := _g("WorldManager")
	var map_id: String = wm.current_map_id
	var cell := _cell(_player())
	_g("MapFog").reveal(map_id,cell)
	var path := output.path_join(id + ".json")
	_check(saves.save_game(),"salvar " + id)
	_check(DirAccess.copy_absolute(saves.save_path,path) == OK, "copiar " + id)
	_check(saves.load_game(),"recarregar " + id)
	await _wait(4)
	_check(wm.current_map_id == map_id and _cell(_player()) == cell,"posição " + id)
	_check(_player().get_node("Inventory").slots.size() == capacity,"capacidade " + id)
	_check(_g("QuestLog").get_status_string(QUEST) == status,"missão " + id)
	var known := []
	for key in report.stops:
		var a: Array = report.stops[key].arrival
		if _g("MapFog").is_revealed("overworld",Vector2i(a[0],a[1])):
			known.append(key)
	if status != "not_started":
		_check(known.size() == report.stops.size(),"viagens descobertas " + id)
	report.fixtures[id] = {"map":map_id,"cell":_xy(cell),"slots":capacity,"quest":status,"discovered":known}
	print(id," ",report.fixtures[id])
