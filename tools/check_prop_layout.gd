extends SceneTree
## Godot --headless --path . --script res://tools/check_prop_layout.gd -- --save-path=<temporário>/
var errors := 0
var grid: Node
var world: Node
var targets := {}
var occupied := {}
var actors := {}
var samples := {}

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		printerr("FALHOU: ",what)

func _run() -> void:
	grid = root.get_node("Grid")
	world = load("res://scenes/world/world_overworld.tscn").instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	grid.has_map()
	var quests := world.get_node("QuestWorld")
	var story := root.get_node("Story")
	var db := root.get_node("QuestDB")
	# Simule até as peças condicionais e etapas mutuamente exclusivas.
	for id: String in story.lore():
		var entry: Dictionary = story.entry(id)
		if entry.has("cell") and entry.get("map","overworld") == "overworld":
			targets[Vector2i(entry.cell[0],entry.cell[1])] = entry.get("kind","tablet")
	for id: String in db.all_ids():
		for step: Dictionary in db.steps(id):
			if step.get("map","overworld") != "overworld" or step.type not in ["use","decide","defend"]:
				continue
			for spot in step.get("points",step.get("options",[])) + [step]:
				if spot.has("cell"):
					targets[Vector2i(spot.cell[0],spot.cell[1])] = spot.get("kind",step.get("kind","clue"))
	for point in get_nodes_in_group("quest_point"):
		targets.erase(point.anchor_cell)
	var added := []
	for cell: Vector2i in targets:
		added.append(quests._point("", -1, cell, {"kind":targets[cell],"verb":"E"}))
	# A crônica é permanente. Outra etapa pode usar exatamente o mesmo lugar.
	var original: Node = get_nodes_in_group("quest_point")[0]
	added.append(quests._point("", -1, original.anchor_cell, {"kind":"book","verb":"E"}))
	grid.refresh_props(world)
	for npc in get_nodes_in_group("npc"):
		if npc.visible:
			actors[grid.cell_of(npc)] = npc.npc_id
	for item in get_nodes_in_group("ground_pickup"):
		actors[grid.cell_of(item)] = item.item_id
	var objects: TileMapLayer = world.get_node("OverworldTiles/Objects")
	var art: Script = load("res://scripts/world/prop_art.gd")
	for key in art.KEYS + art.CARVINGS:
		var tex: AtlasTexture = art.texture(key)
		_check(tex.region.has_area() and Rect2(Vector2.ZERO,tex.atlas.get_size()).encloses(tex.region),key+" recorte "+str(tex.region))
		_check(tex.region.size == art.bounds(key).size, key+" escala nativa "+str(tex.region))
		_check(tex.atlas.get_size() == (Vector2(128,64) if key in art.CARVINGS else Vector2(320,320)), key+" atlas redimensionado")
	for point in get_nodes_in_group("quest_point"):
		var c: Vector2i = grid.cell_of(point)
		var at := "%s %s (%s)" % [point.info.kind, c, point.anchor_cell]
		_check(not occupied.has(c),at+" sobre "+str(occupied.get(c)))
		_check(not actors.has(c),at+" sobre "+str(actors.get(c)))
		_check(objects.get_cell_source_id(c) == -1,at+" sobre objeto fixo")
		_check(not grid.is_walkable(c) and grid._astar.is_point_solid(c),at+" sem colisão")
		_check(grid.is_walkable(point.anchor_cell),at+" marcador inacessível")
		var access: Vector2i = point.approach_cell
		_check(grid.is_walkable(access),at+" acesso bloqueado")
		if access != point.anchor_cell:
			var route: Array = grid.find_path(point.anchor_cell,access,null,true)
			_check(not route.is_empty() and route[-1] == access, at+" sem caminho")
		_check(point.position.distance_to(grid.cell_to_world(access)) <= point.interact_range, at+" fora do alcance")
		occupied[c] = at
		samples[point.info.kind] = point
		samples[point._relic()] = point
	var towns := 0
	var relief := world.get_node("OverworldRelief")
	for center: Vector2i in relief.fountains:
		for side in [Vector2i.LEFT,Vector2i.RIGHT]:
			_check(not grid.is_walkable(center + side),"borda da fonte sem colisão em "+str(center + side))
	for cell in objects.get_used_cells():
		var key: String = objects.get_cell_tile_data(cell).get_custom_data("name")
		key = relief._displays.get(cell, key)
		if key == "barrel":
			samples[key] = cell
		if key == "market_stall" and relief._stalls.get(cell,7) == 6:
			key = "forge"
		if key.begins_with("market_") or key in ["well","fountain","forge"]:
			samples[key] = cell
			var rect: Rect2 = art.bounds(key, relief._stalls.has(cell))
			for d in art.overhang(rect):
				_check(not occupied.has(cell+d), "%s %s cobre %s" % [key,cell,occupied.get(cell+d)])
		if key in ["well","market_stall","signpost","fountain","forge"]:
			towns += 1
			_check(not grid.is_walkable(cell),"%s sem colisão %s" % [key,cell])
			_check(not actors.has(cell),"%s %s sobre %s" % [key,cell,actors.get(cell)])
			samples[key] = cell
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots=") and DisplayServer.get_name() != "headless":
			await _shots(arg.trim_prefix("--shots="))
	var freed: Vector2i = grid.cell_of(added[-1])
	added[-1].queue_free()
	await process_frame
	grid.refresh_props(world)
	_check(grid.is_walkable(freed) and not grid._astar.is_point_solid(freed),"colisão depois de remover")
	print("check_prop_layout: %d pontos, %d estruturas, %d falhas" % [occupied.size(),towns,errors])
	quit(1 if errors else 0)

func _shots(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var cam := Camera2D.new()
	root.add_child(cam)
	cam.zoom = Vector2(4,4)
	cam.make_current()
	for key in ["well","market_stall","market_armas","forge","fountain","signpost","oven","notice","tablet","book","satchel","toy","cart_toy","old_wheel","height_marks","barrel","clue"]:
		if not samples.has(key):
			continue
		var item: Variant = samples[key]
		cam.position = grid.cell_to_world(item) if item is Vector2i else item.position
		cam.force_update_scroll()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(key+".png"))
