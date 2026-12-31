extends SceneTree
## Confere as plantas gráficas e a passagem pela grade real de colisão.
## godot --headless --path . --script res://tools/check_houses.gd

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		printerr(what)
		failures += 1

func _run() -> void:
	var world := (load("res://scenes/world/world_overworld.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	var grid := root.get_node("Grid")
	var ground: TileMapLayer = world.get_node("OverworldTiles/Ground")
	var props: TileMapLayer = world.get_node("OverworldTiles/Objects")
	var relief := world.get_node("OverworldRelief")
	var doors := props.get_used_cells_by_id(0, Vector2i(7,4))
	var layouts: Dictionary = relief._houses
	var atlas := Image.new()
	if atlas.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/tiles/houses.png")) != OK:
		printerr("Não foi possível ler o atlas das casas")
		quit(1)
		return
	check(relief._door_fronts.z_index > 0, "Parede da entrada atrás dos personagens")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	check(doors.size() == 17 * 8 + 5 * 21 + 13 + 17 and layouts.size() == 17 * 8, "Quantidade incorreta de entradas ou plantas")
	var sacred := preload("res://scripts/world/sacred_layout.gd")
	for offset: Vector2i in sacred.SHRINE_SOLIDS:
		var cell: Vector2i = sacred.KAELOR + offset
		check(relief._displays.get(cell) == "" and props.get_cell_source_id(cell) >= 0, "Base do santuário em %s" % cell)
	for target in [Vector2i(407,-81), sacred.NINE + Vector2i.DOWN]:
		var route: Array = grid.find_path(target + Vector2i(0,4), target, null, true)
		check(not route.is_empty() and route.back() == target, "Acesso à leitura bloqueado em %s" % target)
	var temples := 0
	for b: Dictionary in relief._lots:
		if b.kind != "temple":
			continue
		temples += 1
		check(b.tex.get_size() == Vector2(b.rect.size * 32), "Planta de templo incorreta em %s" % b.door)
		for x in 2:
			var step: Vector2i = b.door + Vector2i(x, 0)
			var lane := [step + Vector2i.DOWN, step, step + Vector2i.UP]
			check(grid.find_path(lane[0], lane[2], null, true) == lane, "Templo inacessível em %s" % step)
			lane.reverse()
			check(grid.find_path(lane[0], lane[2], null, true) == lane, "Saída bloqueada em %s" % step)
			check(relief.passage_cells().has(step) and relief.doorway_offset(ground.map_to_local(step)) == Vector2.ZERO,
				"Degraus fora do eixo em %s" % step)
		for offset: Vector2i in relief.Sacred.Layout.TEMPLE_SOLIDS:
			var pos: Vector2i = b.rect.position + offset
			check(relief._displays.get(pos) == "" and props.get_cell_source_id(pos) >= 0, "Base sem colisão em %s" % pos)
	check(temples == 5, "Faltam templos")
	var wings := 0
	var finishes := {}
	var counts := {}
	check(atlas.get_size() == Vector2i(192 * relief.ENTRIES.size(), 384 * relief.HOUSE_BIOMES.size()),
		"Dimensões incorretas do atlas de casas")
	for origin: Vector2i in layouts:
		var src: Rect2 = layouts[origin]
		var size := Vector2i(src.size / 32)
		var door: Vector2i = relief.ENTRIES[int(src.position.x / 192)]
		var cell := origin + door
		check(doors.has(cell), "Arte desalinhada em %s" % origin)
		var facing := Vector2i.ZERO
		if door.x == 0:
			facing = Vector2i.LEFT
		elif door.x == size.x - 1:
			facing = Vector2i.RIGHT
		else:
			facing = Vector2i.UP if door.y == 0 else Vector2i.DOWN
		var outside := cell + facing
		var inside := cell - facing
		var door_center := ground.to_global(ground.map_to_local(cell))
		var offset: Vector2 = relief.doorway_offset(door_center)
		check(offset.y < 0 if facing.x != 0 else offset.x < 0, "Desenho fora do vão em %s" % cell)
		for end in [inside, outside]:
			check(relief.doorway_offset(ground.to_global(ground.map_to_local(end))) == Vector2.ZERO,
				"Desvio visual fora da porta em %s" % cell)
		# No meio da escada, o vão fica livre e a viga cobre o jogador.
		var cutout := Vector2i(int(src.position.x / 192) * 32, int(src.position.y) + 160)
		var opening := Vector2i(16, 5) if facing.x != 0 else Vector2i(5, 16)
		var beam := Vector2i(16, 11) if facing.x != 0 else Vector2i(11, 16)
		check(atlas.get_pixelv(cutout + opening).a == 0.0, "Escada encoberta em %s" % cell)
		var pixel := atlas.get_pixelv(cutout + beam)
		check(pixel.a == 1.0 and pixel == atlas.get_pixelv(Vector2i(src.position) + door * 32 + beam),
			"Viga desalinhada em %s" % cell)
		var plaza := Vector2i.ZERO
		var biome := "forest"
		for place in layout["settlements"]:
			var center := Vector2i(place.cell[0], place.cell[1])
			if center.distance_squared_to(cell) < plaza.distance_squared_to(cell):
				plaza = center
				biome = place.biome
		var style := int(src.position.y / 192)
		check(relief.HOUSE_BIOMES[style % relief.HOUSE_BIOMES.size()] == biome,
			"Casa de outro bioma em %s (%s)" % [origin, biome])
		var finish := int(style / float(relief.HOUSE_BIOMES.size()))
		finishes[plaza] = int(finishes.get(plaza, 0)) | (1 << finish)
		counts[biome] = int(counts.get(biome, 0)) + 1
		var street: Array = grid.find_path(plaza, inside, null, true)
		check(not street.is_empty() and street.back() == inside, "Casa inacessível da praça em %s" % origin)
		for target in [inside, cell, outside]:
			check(grid.is_walkable(target), "Entrada bloqueada em %s" % target)
		var path: Array = grid.find_path(outside, inside, null, true)
		check(path == [outside,cell,inside], "Entrada inacessível em %s" % cell)
		var back: Array = grid.find_path(inside, outside, null, true)
		check(back == [inside,cell,outside], "Saída inacessível em %s" % cell)
		if size.y == 6:
			wings += 1
			var annex := origin + Vector2i(3,4)
			path = grid.find_path(outside, annex, null, true)
			check(not path.is_empty() and path.back() == annex, "Anexo inacessível em %s" % annex)
		for x in size.x:
			for y in size.y:
				var local := Vector2i(x,y)
				if size.y == 6 and x < 2 and y >= 4:
					continue
				var wall := x == 0 or y == 0 or x == size.x-1 or y == size.y-1
				if size.y == 6 and x <= 2 and y >= 3:
					wall = true
				var td := ground.get_cell_tile_data(origin + local)
				check(td != null and (td.get_collision_polygons_count(0) > 0) == (wall and local != door),
					"Colisão incompatível com a planta em %s" % (origin + local))
	check(wings == 17, "Quantidade incorreta de anexos")
	for plaza in finishes:
		check(finishes[plaza] == 3, "Falta uma variação de casa em %s" % plaza)
	print("Casas por bioma: ", counts)
	print("Casas: %d, em L: %d, falhas: %d" % [layouts.size(),wings,failures])
	quit(1 if failures else 0)
