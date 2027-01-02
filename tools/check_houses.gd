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
	# A calçada da oficina fica livre ao lado da parede.
	var corner := Vector2i(-15,-35)
	check(relief._perimeter.has(corner) and not grid.is_walkable(corner), "Base sem colisão")
	var west := corner + Vector2i.LEFT
	var northwest := corner - Vector2i.ONE
	check(grid.is_walkable(northwest) and grid.is_walkable(west), "Parede bloqueou a calçada")
	check(grid.find_path(northwest, west, null, true) == [northwest,west], "Desvio ao lado da parede")
	var atlas := Image.new()
	if atlas.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/tiles/houses.png")) != OK:
		printerr("Não foi possível ler o atlas das casas")
		quit(1)
		return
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
		# O tapete vai de pilar a pilar da porta (tools/build_temples.py).
		var art: Image = b.tex.get_image()
		if art != null and not art.is_empty():
			if art.is_compressed():
				art.decompress()
			var edge: int = (b.door.x - b.rect.position.x) * 32 + 4
			for y in [140, 150, 240, 340]:
				var line := art.get_pixel(edge, y)
				check(line.get_luminance() < 0.25 and art.get_pixel(edge + 55, y).get_luminance() < 0.25, "Tapete fora da porta em %s" % b.door)
		else:
			check(false, "Textura do templo ilegível em %s" % b.door)
		for x in 2:
			var step: Vector2i = b.door + Vector2i(x, 0)
			var lane := [step + Vector2i.DOWN, step, step + Vector2i.UP]
			check(grid.find_path(lane[0], lane[2], null, true) == lane, "Templo inacessível em %s" % step)
			lane.reverse()
			check(grid.find_path(lane[0], lane[2], null, true) == lane, "Saída bloqueada em %s" % step)
			check(relief.passage_cells().has(step) and not relief._face_at.has(step), "Parede no vão do templo em %s" % step)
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
		check(not relief._face_at.has(cell), "Parede desenhada no vão em %s" % cell)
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
