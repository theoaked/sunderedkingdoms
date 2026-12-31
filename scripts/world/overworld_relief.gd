extends Node2D
## Apresentação do overworld. Lê as camadas mestras mesmo nas bordas dos
## chunks. A física e o minimapa continuam usando as células originais.
const ATLAS := preload("res://assets/tiles/relief.png")
const HOUSES := preload("res://assets/tiles/houses.png")
## Colunas de build_houses.py. Cada planta cobre inclusive a porta e as
## quinas. A abertura está na mesma célula usada por Grid.
const ENTRIES := [Vector2i(0,1), Vector2i(0,2), Vector2i(4,2), Vector2i(4,2),
	Vector2i(2,0), Vector2i(3,0), Vector2i(2,3), Vector2i(3,3)]
const WING := 2
const OUTWARD := [Vector2i.LEFT, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.RIGHT,
	Vector2i.UP, Vector2i.UP, Vector2i.DOWN, Vector2i.DOWN]
const HOUSE_WALLS := ["house_wall", "adobe_wall", "timber_wall"]
# Ordem das linhas de build_houses.py, repetida para o segundo acabamento.
const HOUSE_BIOMES := ["forest", "desert", "snow", "plains"]
const CORNER_UV := [Vector2.ZERO, Vector2(0,64), Vector2(0,128), Vector2.ZERO]
const WORLD := preload("res://assets/tiles/world_tiles.png")
const BIOMES := preload("res://assets/tiles/biome_tiles.png")
const Sacred := preload("res://scripts/world/sacred_art.gd")
var _sacred := Sacred.new()
const Art := preload("res://scripts/world/architecture.gd")
const STYLES := {"town_wall": 0, "stone_wall": 3, "sandstone_wall": 1, "snow_stone_wall": 2, "ruin_wall": 4}
const CLIFFS := {"mountain_wall": 6, "obsidian_wall": 16}
const TREES := {
	"tree_0": 0, "tree_1": 1, "tall_tree_0": 2, "tall_tree_1": 3,
	"pine_snow_0": 4, "pine_snow_1": 5,
}
const DETAILS := {"bush_0": 2, "bush_1": 3}
var ground: TileMapLayer
var objects: TileMapLayer
var _area := Rect2i()
var _rows: Array[Node2D] = []
var _walls := {}
var _cliffs := {}
var _fences := {}
var _docks := {}
var _houses := {}
var _doors := {}
var _passages := {}
var _props := {}
var _edges_by_cell := {}
var _accents := {}
var _stalls := {}
## Células sob beirais e toldos. Livres para caminhar, sem outras peças.
var prop_overhang := {}
var fountains: Array[Vector2i] = []
var _displays := {}
var _avenues: Array[Vector2i] = []
const COURTS := preload("res://assets/tiles/courts.png")
const SEATS := ["bastiao", "altarrubra", "porto_bruma", "solmorto", "fortefrio"]
## Oficina fora das capitais: usa a bancada da capital do mesmo bioma.
const WORKSHOP_SEAT := {"duna": "solmorto"}
## Plantas grandes: x em houses_large.png, tamanho e linha da frente da porta.
const LARGE_PATH := "res://assets/tiles/houses_large.png"
const LARGE_PLANS := {"inn": [0, 0], "home": [448, 32], "workshop": [704, 64], "stable": [960, 96], "tavern": [1216, 128]}
const LARGE_ROW := 320
## Prédios das cidades (build_houses.py, CIVIC): coluna em houses_civic.png e
## linha da frente da porta na última coluna.
const CIVIC := preload("res://assets/tiles/houses_civic.png")
const CIVIC_PLANS := {"shop": [0, 0], "bank": [288, 32], "guild": [608, 64], "lodge": [1056, 96], "temple": [1696, 128],
	"tribunal": [2080, 160], "jail": [2528, 192], "barracks": [2912, 224], "cottage": [3232, 256]}
const CIVIC_ROW := 384
const CIVIC_FRONTS := 3456
## Salão da corte por dentro, em células (build_courts.py, `halls`).
const HALL := Vector2i(21, 14)
const HALL_FLOOR := preload("res://assets/tiles/courts_hall.png")
const FURNITURE_PATH := "res://data/house_furniture.json"
const FLAME_STEP := 0.16
const WARM := Color(1.0, 0.7, 0.36)
var _large_tex: Texture2D
var _lots: Array[Dictionary] = []    # {rect, src, door, front}
var _south_gates: Array[Vector2i] = []
var _furniture := {}                  # fileira -> móveis parados
var _rugs: Array[Dictionary] = []
var _lit: Array[Dictionary] = []      # móveis com chama, um nó por peça visível
var _flames: Array[Node2D] = []
var _flame_left := 0.0
var _lamps := {}                      # célula -> nome (tocha, fogueira, poço)
const SECTOR := 16
var _lights := {}                     # setor de 16 células -> luzes
var _bed_spots := {}                  # célula noroeste -> tamanho
var _beds := {}                       # célula noroeste -> Bed perto da tela
var _halls := {}
var _court_props := {}
var _floor := Node2D.new()
var _door_fronts := Node2D.new()
const SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

func setup(tiles: Node) -> void:
	add_to_group("overworld_relief")
	ground = tiles.get_node("Ground")
	objects = tiles.get_node("Objects")
	_index_large()
	_index_houses()
	# Só o desenho de Objects é substituído. O streamer copia self_modulate.
	objects.self_modulate.a = 0.0
	y_sort_enabled = true
	_floor.z_index = -1
	_floor.draw.connect(_draw_floor)
	add_child(_floor)
	if tiles.get_parent().get("map_id") == "overworld":
		_sacred.field(self, _floor)
		for offset: Vector2i in Sacred.Layout.SHRINE_SOLIDS:
			var cell := Sacred.Layout.KAELOR + offset
			if _tile(objects, cell) == "crate":
				_displays[cell] = ""
	_door_fronts.z_index = 1
	_door_fronts.draw.connect(_draw_door_fronts)
	add_child(_door_fronts)
	for npc in tiles.get_parent().get_children():
		if not npc is NPC:
			continue
		var counter := ground.local_to_map(npc.position) + Vector2i.DOWN
		if npc.npc_id.begins_with("court_"):
			var style := SEATS.find(npc.get_meta("place"))
			_halls[counter + Vector2i(-10,-2)] = style
			_displays[counter + Vector2i(0,-2)] = ""
			# Estandartes nas duas paredes do salão, entre as portas e o trono.
			for x: int in [-7, -3, 3, 7]:
				for y: int in [-3, 12]:
					_court_props[counter + Vector2i(x,y)] = Vector2(64,style*256+192)
			# O trono fica a (-32, -33) do centro da praça em todas as cidades.
			_avenues.append(counter + Vector2i(32, 23))
			_south_gates.append(counter + Vector2i(32, 41))
		if _tile(objects, counter) == "market_stall":
			npc.name_label.position.y = -59
			_stalls[counter] = 6 if npc.shop_id.get_slice("_", 1) in ["forja", "armas"] else 7
	_index_furniture()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var cells := Rect2i(Vector2i((view.position / 32).floor()), Vector2i((view.size / 32).ceil()) + Vector2i.ONE)
	if not _area.encloses(cells.grow(2)) or _area.size.x > cells.size.x + 20:
		_area = cells.grow(7)
		_refresh()
		_refresh_beds()
	_flame_left -= delta
	if _flame_left <= 0.0 and not get_tree().paused:
		_flame_left = FLAME_STEP
		for flame in _flames:
			if flame.visible:
				flame.queue_redraw()

func _tile(layer: TileMapLayer, cell: Vector2i) -> String:
	var data := layer.get_cell_tile_data(cell)
	return String(data.get_custom_data("name")) if data else ""

func _index_large() -> void:
	if not FileAccess.file_exists(FURNITURE_PATH):
		return
	if ResourceLoader.exists(LARGE_PATH):
		_large_tex = load(LARGE_PATH)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FURNITURE_PATH))
	for b: Dictionary in data.buildings:
		var origin := Vector2i(b.origin[0], b.origin[1])
		var size := Vector2i(b.size[0], b.size[1])
		var door := Vector2i(b.door[0], b.door[1])
		if _tile(objects, door) != "door_open":
			continue
		if b.kind == "temple":
			_lots.append({"kind": b.kind, "rect": Rect2i(origin, size), "door": door,
				"tex": Sacred.TEMPLES[b.place], "src": Rect2(0,0,384,352)})
			_sacred.temple(self, b.place, origin, int(b.finish))
			for offset: Vector2i in Sacred.Layout.TEMPLE_SOLIDS:
				_displays[origin + offset] = ""
			for x in 2:
				for y in [-1, 0, 1]:
					_passages[door + Vector2i(x,y)] = door
			continue
		var civic: bool = CIVIC_PLANS.has(b.kind)
		var top := int(b.finish) * (CIVIC_ROW if civic else LARGE_ROW)
		var plan: Array = CIVIC_PLANS[b.kind] if civic else LARGE_PLANS[b.kind]
		_lots.append({"kind": b.kind, "rect": Rect2i(origin, size), "door": door, "tex": CIVIC if civic else _large_tex,
			"src": Rect2(plan[0], top, size.x * 32, size.y * 32),
			"front": Rect2(CIVIC_FRONTS if civic else 928, top + plan[1], 32, 32)})
		if b.has("stand"):
			_index_stand(b)
		_doors[door] = Vector2i.DOWN
		for y in [-1, 0, 1]:
			_passages[door + Vector2i(0, y)] = door
		if b.kind == "stable":
			# Baias, cercado e fardos: a arte é do StableYard.
			var stable: Dictionary = data.stables[b.place]
			for r in [Rect2i(origin + Vector2i.ONE, size - Vector2i(2, 2)), Rect2i(origin + Vector2i(size.x, 0), Vector2i(2, size.y)),
					Rect2i(stable.yard[0] + 1, stable.yard[1] + 1, stable.yard[2] - 2, stable.yard[3] - 2)]:
				for y in range(r.position.y, r.end.y):
					for x in range(r.position.x, r.end.x):
						_displays[Vector2i(x, y)] = ""

## Vitrine do ofício, duas células à esquerda de quem atende.
func _index_stand(b: Dictionary) -> void:
	var cell := Vector2i(b.stand[0], b.stand[1])
	if b.use == "couro":
		_court_props[cell] = Vector2(128, SEATS.find(b.place)*256+192)
		_displays[cell] = ""
	else:
		_displays[cell] = "market_" + String(b.use)

## Móveis fixos: cada peça fica na fileira da célula mais ao sul, como as
## paredes. O objeto sólido que o gerador pintou por baixo não é desenhado.
func _index_furniture() -> void:
	if not FileAccess.file_exists(FURNITURE_PATH):
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FURNITURE_PATH))
	for f: Dictionary in data.furniture:
		var info := FurnitureArt.info(f.kind)
		if info.is_empty():
			continue
		var cell := Vector2i(f.cell[0], f.cell[1])
		var cells := FurnitureArt.cells(f.kind, cell, f.facing)
		if info.solid and _tile(objects, cell).is_empty():
			continue
		for g in cells:
			_displays[g] = ""
			_court_props.erase(g)
		var piece := {"cell": cell, "kind": f.kind, "style": f.style, "facing": f.facing, "row": cells[-1].y}
		if info.function == "sleep":
			_bed_spots[cell] = FurnitureArt.size(f.kind, f.facing)
		if info.layer == "floor":
			_rugs.append(piece)
		elif info.function == "light":
			_lit.append(piece)
		else:
			if not _furniture.has(piece.row):
				_furniture[piece.row] = []
			_furniture[piece.row].append(piece)
	for row in _furniture:
		_furniture[row].sort_custom(func(a, b): return a.cell.x < b.cell.x)
	var tiles := objects.tile_set
	for i in tiles.get_source_count():
		var source := tiles.get_source(tiles.get_source_id(i)) as TileSetAtlasSource
		for k in source.get_tiles_count():
			var at := source.get_tile_id(k)
			var key := String(source.get_tile_data(at, 0).get_custom_data("name"))
			if key in ["torch", "campfire", "well", "market_stall", "fountain", "forge"]:
				for cell in objects.get_used_cells_by_id(tiles.get_source_id(i), at):
					if key in ["torch", "campfire", "well"]:
						_lamps[cell] = key
					if not key in ["torch", "campfire"] and not _displays.has(cell):
						if key == "fountain":
							fountains.append(cell)
						var rect := Art.Relics.bounds(key, _stalls.has(cell))
						for dir in Art.Relics.overhang(rect):
							prop_overhang[cell+dir] = true
	for cell: Vector2i in _displays:
		var key := String(_displays[cell])
		if key.begins_with("market_"):
			for dir in Art.Relics.overhang(Art.Relics.bounds(key)):
				prop_overhang[cell+dir] = true

func _draw_piece(canvas: CanvasItem, piece: Dictionary) -> void:
	FurnitureArt.draw(canvas, piece.kind, piece.style, Vector2(piece.cell * 32), piece.facing,
		FurnitureArt.flame_frame(piece.kind, piece.cell))

func _draw_flame(flame: Node2D) -> void:
	flame.draw_set_transform(-flame.position)
	_draw_piece(flame, flame.get_meta("piece"))

## Luzes dentro da área (células), em pixels do mundo, para acender à noite:
## portas e janelas, lareiras, luminárias, tochas, fogueiras e poços.
func light_points(area: Rect2i) -> Array:
	if _lights.is_empty():
		_index_lights()
	var out := []
	var first := _sector(area.position)
	var last := _sector(area.end - Vector2i.ONE)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for l: Dictionary in _lights.get(Vector2i(x, y), []):
				if area.has_point(l.cell):
					out.append(l)
	return out

static func _sector(cell: Vector2i) -> Vector2i:
	return Vector2i((Vector2(cell) / SECTOR).floor())

func _index_lights() -> void:
	var add := func(pos: Vector2, radius: float, color := WARM) -> void:
		var cell := Vector2i((pos / 32).floor())
		var key := _sector(cell)
		if not _lights.has(key):
			_lights[key] = []
		_lights[key].append({"pos": to_global(pos), "color": color, "radius": radius, "cell": cell})
	var plots: Array[Rect2i] = []
	for origin: Vector2i in _houses:
		plots.append(Rect2i(origin, Vector2i(_houses[origin].size / 32)))
	for b in _lots:
		plots.append(b.rect)
	for lot in plots:
		var p := Vector2(lot.position * 32)
		var size := Vector2(lot.size * 32)
		# Luz do cômodo e janelas das fachadas sul e leste.
		if lot.size.x < 11:
			add.call(p + size / 2.0, size.length() * 0.42)
		else:
			# Prédio grande: uma luz a cada quatro células, mais ou menos.
			var across := ceili(lot.size.x / 5.0)
			var down := ceili(lot.size.y / 5.0)
			for j in down:
				for i in across:
					add.call(p + size * Vector2((i + 0.5) / across, (j + 0.5) / down), 104.0)
		var step := 3 if lot.size.x < 14 else 4
		for x in range(2, lot.size.x - 1, step):
			add.call(p + Vector2(x * 32, size.y - 12), 46.0)
		add.call(p + Vector2(size.x - 12, 64), 46.0)
	for door: Vector2i in _doors:
		# Entre as duas lanternas da soleira.
		var side: bool = _doors[door].x != 0
		add.call(Vector2(door * 32) + (Vector2(12, 5) if side else Vector2(5, 12)), 64.0)
	for origin: Vector2i in _halls:
		for x: int in [112, 336, 560]:
			for y: int in [96, 320]:
				add.call(Vector2(origin * 32) + Vector2(x, y), 150.0)
	for piece in _lit:
		var l := FurnitureArt.light(piece.kind, piece.style, piece.facing)
		add.call(Vector2(piece.cell * 32) + l.pos, l.radius, l.color)
	for cell: Vector2i in _lamps:
		match _lamps[cell]:
			"well":
				add.call(Vector2(cell * 32) + Vector2(16, 6), 40.0, Color(0.55, 0.8, 1.0))
			"torch":
				add.call(Vector2(cell * 32) + Vector2(10, 4), 88.0)
			"campfire":
				add.call(Vector2(cell * 32) + Vector2(16, 14), 128.0, Color(1.0, 0.6, 0.28))

## Pontos de dormir só perto da tela: nascem e somem com a área desenhada.
func _refresh_beds() -> void:
	for cell: Vector2i in _beds.keys():
		if not _area.has_point(cell):
			_beds[cell].queue_free()
			_beds.erase(cell)
	for cell: Vector2i in _bed_spots:
		if _area.has_point(cell) and not _beds.has(cell):
			_beds[cell] = Bed.place(self, cell, _bed_spots[cell])

func _index_houses() -> void:
	# As portas das casas ficam em Objects, com piso por dentro e rua por fora.
	for door in objects.get_used_cells_by_id(0, Vector2i(7, 4)):
		if _passages.has(door):
			continue
		var found := false
		for plan in ENTRIES.size():
			var normal: Vector2i = OUTWARD[plan]
			if not _tile(ground, door - normal).begins_with("wood_"):
				continue
			var origin: Vector2i = door - ENTRIES[plan]
			var width := 5 if plan < 4 else 6
			var material := _tile(ground, origin).trim_suffix("_0").trim_suffix("_1")
			if material not in HOUSE_WALLS:
				continue
			var corners := [Vector2i(width-1,0), Vector2i(0,3), Vector2i(width-1,3)]
			if plan == WING:
				corners.append_array([Vector2i(2,5), Vector2i(4,5)])
			var matched := true
			for offset: Vector2i in corners:
				if not _tile(ground, origin + offset).begins_with(material):
					matched = false
					break
			if matched:
				# Mesmo tile de colisão na floresta e na planície. A região
				# decide a arquitetura e a posição mantém o acabamento estável.
				var region := WorldRegions.region_at("overworld", door)
				var biome := HOUSE_BIOMES.find(WorldRegions.biome(region))
				# As portas opostas de uma aldeia ficam a seis células uma
				# da outra. Alternar por lote mantém os dois estilos na praça.
				var finish := (floori(door.x / 6.0) + floori(door.y / 8.0)) & 1
				var style := maxi(biome, 0) + finish * HOUSE_BIOMES.size()
				_houses[origin] = Rect2(plan * 192, style * 192, width * 32, 192 if plan == WING else 128)
				_doors[door] = normal
				for cell in [door - normal, door, door + normal]:
					_passages[cell] = door
				found = true
				break
		if not found:
			push_warning("Planta de casa desconhecida na entrada %s" % door)

## Células de passagem das portas (dentro, soleira e rua).
func passage_cells() -> Array:
	return _passages.keys()

func doorway_offset(world_position: Vector2) -> Vector2:
	# A escada recua para cima e para a esquerda. Acompanhar a projeção
	# só no desenho, voltando ao centro da grade nos dois extremos do passo.
	var pos := ground.to_local(world_position)
	var cell := ground.local_to_map(pos)
	if not _passages.has(cell):
		return Vector2.ZERO
	var door: Vector2i = _passages[cell]
	# Degraus frontais dos templos acompanham a grade sem desvio lateral.
	if not _doors.has(door):
		return Vector2.ZERO
	var delta := pos - ground.map_to_local(door)
	var normal: Vector2i = _doors[door]
	var lateral := normal.x != 0
	var depth := delta.x if lateral else delta.y
	var weight := smoothstep(-32.0, -6.0, depth) * (1.0 - smoothstep(4.0, 32.0, depth))
	var offset := Vector2(0, -8) if lateral else Vector2(-16, -4)
	return (offset * weight).round()

func _piece(canvas: Node2D, p: Vector2, col: int, row: int) -> void:
	canvas.draw_texture_rect_region(ATLAS, Rect2(p - Vector2(16, 16), Vector2(64, 64)),
		Rect2(col * 64, row * 64, 64, 64))

func _edges(cell: Vector2i, key: String) -> void:
	for side in 4:
		var other := _tile(ground, cell + SIDES[side])
		var kind := -1
		match key:
			"dirt", "road_dirt":
				if other.begins_with("grass_"):
					kind = 0
				elif other.begins_with("plains_"):
					kind = 1
				elif other.begins_with("desert_sand") or other == "dune_ridge":
					kind = 6
			"snow_path":
				if other in ["snow_0", "snow_1", "snow_2", "ice_0"]:
					kind = 5
			"sea_shallow", "oasis_water":
				if other in ["sand_0", "sand_1", "beach_sand", "desert_sand_0", "desert_sand_1", "desert_sand_2", "dune_ridge"]:
					kind = 7
			"shallow_water":
				if other.begins_with("grass_"):
					kind = 2
			"deep_water", "sea_deep":
				if other in ["shallow_water", "sea_shallow"]:
					kind = 3
			"paving", "road_cobble", "sandstone_floor":
				if not other.begins_with(key):
					kind = 4
		if kind >= 0:
			var variant := hash(cell) & 3
			_floor.draw_texture_rect_region(ATLAS, Rect2(Vector2(cell * 32), Vector2(32, 32)),
				Rect2(kind * 32 + (variant % 2) * 256, 1280 + (variant >> 1) * 128 + side * 32, 32, 32))

func _refresh() -> void:
	_walls.clear()
	_cliffs.clear()
	_fences.clear()
	_docks.clear()
	_props.clear()
	_edges_by_cell.clear()
	_accents.clear()
	for y in range(_area.position.y, _area.end.y):
		for x in range(_area.position.x, _area.end.x):
			var cell := Vector2i(x, y)
			var key := _tile(ground, cell).trim_suffix("_0").trim_suffix("_1")
			if STYLES.has(key):
				_walls[cell] = STYLES[key]
			elif CLIFFS.has(key):
				_cliffs[cell] = CLIFFS[key]
			elif key == "dock_wood":
				_docks[cell] = Art.style_for(cell)
			elif key in ["paving", "road_cobble", "sandstone_floor", "snow_path", "dirt", "road_dirt", "shallow_water", "deep_water", "sea_deep", "sea_shallow", "oasis_water"]:
				_edges_by_cell[cell] = key
			var prop := _tile(objects, cell)
			if prop == "door_open":
				continue
			if prop in ["fence_h", "fence_v"]:
				_fences[cell] = Art.style_for(cell)
			elif not prop.is_empty():
				var display: String = _displays.get(cell, prop)
				if not display.is_empty():
					_props[cell] = display
			elif (hash(cell) & 7) == 0:
				match key:
					"grass", "grass_2", "forest_floor", "plains_grass", "plains_grass_2":
						_accents[cell] = (hash(cell) >> 4) & 1
					"road_dirt", "dirt", "desert_sand", "desert_sand_2", "sand":
						if (hash(cell) & 8) == 0:
							_accents[cell] = 2
					"road_cobble", "paving", "sandstone_floor":
						_accents[cell] = 3
					"shallow_water", "oasis_water":
						_accents[cell] = 4
					"snow", "snow_2", "snow_path":
						_accents[cell] = 5
	# Uma fileira por altura visível, reutilizada ao andar ou trocar o zoom.
	while _rows.size() < _area.size.y:
		var row := Node2D.new()
		row.draw.connect(_draw_row.bind(row))
		_rows.append(row)
		add_child(row)
	for i in _rows.size():
		var row := _rows[i]
		row.visible = i < _area.size.y
		row.position.y = (_area.position.y + i) * 32 + 15
		row.queue_redraw()
	var used := 0
	for piece in _lit:
		if not _area.has_point(piece.cell):
			continue
		if used == _flames.size():
			var flame := Node2D.new()
			flame.draw.connect(_draw_flame.bind(flame))
			_flames.append(flame)
			add_child(flame)
		_flames[used].position = Vector2(piece.cell.x * 32, piece.row * 32 + 15)
		_flames[used].set_meta("piece", piece)
		_flames[used].visible = true
		_flames[used].queue_redraw()
		used += 1
	for i in range(used, _flames.size()):
		_flames[i].visible = false
	_floor.queue_redraw()
	_door_fronts.queue_redraw()

func _draw_door_fronts() -> void:
	Art.draw_front(_door_fronts, _cliffs)
	# A ombreira e a lanterna encobrem só os pixels que cruzam a parede.
	# O recorte é fixo, inclusive entre dois passos da grade.
	for origin: Vector2i in _houses:
		var src: Rect2 = _houses[origin]
		var plan := int(src.position.x / 192)
		var cell: Vector2i = origin + ENTRIES[plan]
		if _area.has_point(cell):
			_door_fronts.draw_texture_rect_region(HOUSES, Rect2(Vector2(cell * 32), Vector2(32,32)),
				Rect2(plan * 32, src.position.y + 160, 32, 32))
	if _large_tex:
		for b in _lots:
			if b.has("front") and _area.has_point(b.door):
				_door_fronts.draw_texture_rect_region(b.tex, Rect2(Vector2(b.door * 32), Vector2(32,32)), b.front)

## Frisos de pedra e metal ladeiam a via do antigo portão até o bairro novo:
## ao norte, o mercado; ao sul, a estalagem e as casas.
func _draw_avenue(gate: Vector2i, south := false) -> void:
	if not _area.intersects(Rect2i(gate - Vector2i(4, 4 if south else 12), Vector2i(9, 20 if south else 17))):
		return
	var style := Art.style_for(gate)
	var trim: Color = [Color("bf955a"),Color("8fd2bc"),Color("9fcee8"),Color("ceac73")][style]
	var dark: Color = [Color("514034"),Color("835332"),Color("516482"),Color("63463d")][style]
	var center := Vector2(gate * 32 + Vector2i(16, 0))
	for side in [-1, 1]:
		var x: float = center.x + side * 74
		for i in range(11):
			var y := center.y + (i + 1 if south else -i - 1) * 32
			_floor.draw_rect(Rect2(x-3,y,7,32), dark)
			_floor.draw_rect(Rect2(x-2,y,2,31), trim)
			_floor.draw_rect(Rect2(x+2,y,1,31), trim)
			for d in range(-4,5):
				var half := 4 - absi(d)
				_floor.draw_rect(Rect2(x-half-1,y+16+d,half*2+3,1),dark)
				_floor.draw_rect(Rect2(x-half,y+16+d,half*2+1,1),trim)
	var rose := center + (Vector2(0, 432) if south else Vector2(0, -192))
	_floor.draw_texture_rect_region(ATLAS, Rect2(rose - Vector2(48,48), Vector2(96,96)), Rect2(384,512,128,128))
	var font := ThemeDB.fallback_font
	# No sul, uma palavra por linha: as casas ladeiam a avenida.
	var lines: Array = [Lang.t("Estalagem"), Lang.t("Carpintaria")] if south else [Lang.t("Lojas · Banco · Guilda")]
	var pos := center + (Vector2(-100, -66) if south else Vector2(-100, 102))
	for i in lines.size():
		var at := pos - Vector2(0, 16 * (lines.size() - 1 - i))
		_floor.draw_string_outline(font, at, lines[i], HORIZONTAL_ALIGNMENT_CENTER, 200, 14, 4, Color("251a1c"))
		_floor.draw_string(font, at, lines[i], HORIZONTAL_ALIGNMENT_CENTER, 200, 14, Color("ffe5aa"))
	for i in range(7):
		var y := pos.y + (16 - i if south else i - 22)
		_floor.draw_rect(Rect2(center.x-i-1,y,i*2+3,2), dark)
		_floor.draw_rect(Rect2(center.x-i,y,i*2+1,1), Color("ffe5aa"))

## Repete o chão de `from` em `cell` (cantos fora da projeção da planta).
func _copy_floor(cell: Vector2i, from: Vector2i) -> void:
	var source := ground.get_cell_source_id(from)
	if source < 0:
		return
	_floor.draw_texture_rect_region(WORLD if source == 0 else BIOMES, Rect2(Vector2(cell * 32), Vector2(32,32)),
		Rect2(Vector2(ground.get_cell_atlas_coords(from) * 32), Vector2(32,32)))

func _draw_floor() -> void:
	# Os cantos de fora da projeção deixam ver o terreno circundante.
	for origin: Vector2i in _houses:
		var src: Rect2 = _houses[origin]
		var bounds := Rect2i(origin, Vector2i(src.size / 32))
		if not _area.intersects(bounds):
			continue
		var biome := int(src.position.y / 192) % HOUSE_BIOMES.size()
		var base := WORLD if biome == 0 else BIOMES
		var uv: Vector2 = CORNER_UV[biome]
		var corners := [Vector2i(bounds.end.x-1, origin.y), origin + Vector2i(0,3)]
		if bounds.size.y == 6:
			corners.append(origin + Vector2i(2,5))
		for cell: Vector2i in corners:
			_floor.draw_texture_rect_region(base, Rect2(Vector2(cell*32), Vector2(32,32)), Rect2(uv, Vector2(32,32)))
	if _large_tex:
		for b in _lots:
			var lot: Rect2i = b.rect
			if _area.intersects(lot):
				_copy_floor(Vector2i(lot.end.x - 1, lot.position.y), Vector2i(lot.end.x, lot.position.y - 1))
				_copy_floor(Vector2i(lot.position.x, lot.end.y - 1), Vector2i(lot.position.x, lot.end.y))
	for cell: Vector2i in _accents:
		var seed_value := hash(cell)
		var offset := Vector2((seed_value >> 8) % 10 - 5, (seed_value >> 12) % 10 - 5)
		var width := -32 if seed_value & 64 else 32
		_floor.draw_texture_rect_region(ATLAS, Rect2(Vector2(cell * 32) + offset, Vector2(width, 32)),
			Rect2(_accents[cell] * 32, 512, 32, 32))
	for cell: Vector2i in _edges_by_cell:
		_edges(cell, _edges_by_cell[cell])
	for door: Vector2i in _doors:
		var normal: Vector2i = _doors[door]
		var cell := door + normal
		if _area.has_point(cell):
			var direction := SIDES.find(normal)
			_floor.draw_texture_rect_region(HOUSES, Rect2(Vector2(cell * 32), Vector2(32,32)),
				Rect2(direction * 32, 128, 32, 32))
	if _area.has_point(Vector2i.ZERO) and _tile(ground, Vector2i.ZERO).begins_with("paving"):
		_floor.draw_texture_rect_region(ATLAS, Rect2(-64, -64, 128, 128), Rect2(384, 512, 128, 128))
	for origin: Vector2i in _halls:
		if _area.intersects(Rect2i(origin, HALL)):
			_floor.draw_texture_rect_region(HALL_FLOOR, Rect2(origin * 32, HALL * 32), Rect2(0, _halls[origin] * HALL.y * 32, HALL.x * 32, HALL.y * 32))
	for gate in _avenues:
		_draw_avenue(gate)
	# A variação de luz é ancorada no mundo. Não muda ao rolar a câmera.
	for y in range(floori(_area.position.y / 16.0), ceili(_area.end.y / 16.0)):
		for x in range(floori(_area.position.x / 16.0), ceili(_area.end.x / 16.0)):
			_floor.draw_texture_rect_region(ATLAS, Rect2(x * 512, y * 512, 512, 512), Rect2(0, 768, 512, 512))
	for cell: Vector2i in _walls:
		# O contorno projetado não cobre todos os pixels nas extremidades.
		var biome := int(_walls[cell])
		if biome == 4:
			biome = 2
		var terrain := WORLD if biome == 0 else BIOMES
		_floor.draw_texture_rect_region(terrain, Rect2(Vector2(cell*32), Vector2(32,32)),
			Rect2(CORNER_UV[biome], Vector2(32,32)))
	for cell: Vector2i in _walls:
		Art.draw_piece(_floor, cell, _walls[cell], Art.Piece.WALL, Art.connections(_walls,cell), true)
	for cell: Vector2i in _fences:
		Art.draw_piece(_floor, cell, _fences[cell], Art.Piece.FENCE, Art.connections(_fences,cell), true)
	for cell: Vector2i in _cliffs:
		Art.draw_piece(_floor, cell, _cliffs[cell], Art.Piece.MASS, Art.mass_mask(_cliffs, cell))
	for cell: Vector2i in _docks:
		var water := 0
		for i in 4:
			var tile := _tile(ground, cell + SIDES[i])
			if tile.begins_with("sea_") or "water" in tile:
				water |= 1 << i
				if i in [1,2]:
					Art.draw_piece(_floor, cell + SIDES[i], _docks[cell], Art.Piece.DOCK, 16+i)
		Art.draw_piece(_floor, cell, _docks[cell], Art.Piece.DOCK, water)
	for origin: Vector2i in _houses:
		var src: Rect2 = _houses[origin]
		var target := Rect2(Vector2(origin * 32), src.size)
		if not target.intersects(Rect2(_area.position * 32, _area.size * 32)):
			continue
		# A sombra acompanha os recuos da fachada, inclusive no anexo em L.
		var shadow := Rect2(target.position + Vector2(7,8), target.size)
		_floor.draw_texture_rect_region(HOUSES, shadow, src, Color(0.08,0.06,0.14,0.28))
		_floor.draw_texture_rect_region(HOUSES, target, src)
	if _large_tex:
		for b in _lots:
			var target := Rect2(Vector2(b.rect.position * 32), b.src.size)
			if _area.intersects(b.rect):
				_floor.draw_texture_rect_region(b.tex, Rect2(target.position + Vector2(7,8), target.size), b.src, Color(0.08,0.06,0.14,0.28))
				_floor.draw_texture_rect_region(b.tex, target, b.src)
	for gate in _south_gates:
		_draw_avenue(gate, true)
	for piece in _rugs:
		if _area.has_point(piece.cell):
			_draw_piece(_floor, piece)
	for cell: Vector2i in _props:
		var prop: String = _props[cell]
		if not Art.ITEMS.has(prop):
			_piece(_floor, Vector2(cell * 32), 1 if TREES.has(prop) else 2 if _large(prop) else 3, 7)

func _draw_row(row: Node2D) -> void:
	var y := floori(row.position.y / 32.0)
	row.draw_set_transform(-row.position)
	for x in range(_area.position.x, _area.end.x):
		var cell := Vector2i(x, y)
		if _walls.has(cell):
			var mask := Art.connections(_walls, cell)
			Art.draw_piece(row, cell, _walls[cell], Art.Piece.WALL, mask)
			if mask in [5,10] and _walls[cell] != 4:
				var axis := Vector2.DOWN if mask == 5 else Vector2.RIGHT
				for shift in [0, 16]:
					Art.draw_item(row, Vector2(cell * 32) + axis * shift, "merlon", _walls[cell])
			if mask in [1,2,4,8] and _walls[cell] != 4:
				var tower := "gate_e" if mask == 2 else "gate_s" if mask == 4 else "wall_end"
				Art.draw_item(row, Vector2(cell * 32), tower, _walls[cell])
				if mask in [2,4]:
					var side := Vector2.RIGHT if mask == 2 else Vector2.DOWN
					Art.draw_item(row, Vector2(cell * 32) + side * 16, "merlon", _walls[cell])
		elif _fences.has(cell):
			Art.draw_piece(row, cell, _fences[cell], Art.Piece.FENCE, Art.connections(_fences,cell))
	for piece: Dictionary in _furniture.get(y, []):
		if piece.cell.x >= _area.position.x - 1 and piece.cell.x < _area.end.x:
			_draw_piece(row, piece)
	for x in range(_area.position.x, _area.end.x):
		var cell := Vector2i(x, y)
		if _court_props.has(cell):
			row.draw_texture_rect_region(COURTS, Rect2(Vector2(cell*32)-Vector2(16,26), Vector2(64,64)),
				Rect2(_court_props[cell],Vector2(64,64)))
		if not _props.has(cell):
			continue
		var p := Vector2(cell * 32)
		var prop: String = _props[cell]
		if prop == "statue":
			_sacred.draw_statue(row, cell)
			continue
		if Art.ITEMS.has(prop):
			var key := "forge" if prop == "market_stall" and _stalls.get(cell, 7) == 6 else prop
			Art.draw_item(row, p, key, Art.style_for(cell), _stalls.has(cell))
			continue
		if TREES.has(prop):
			var col: int = TREES[prop]
			if col < 4 and hash(cell) & 1:
				col = (col + 2) % 4
			_piece(row, p, col, 6)
			continue
		if DETAILS.has(prop):
			_piece(row, p, DETAILS[prop], 10)
			continue
		var tex := WORLD if objects.get_cell_source_id(cell) == 0 else BIOMES
		var src := Rect2(Vector2(objects.get_cell_atlas_coords(cell) * 32), Vector2(32, 32))
		var size := 48 if _large(prop) else 32
		row.draw_texture_rect_region(tex, Rect2(p + Vector2((32-size)/2.0, 32-size), Vector2(size, size)), src)

## O objeto da célula saiu do mapa (arbusto queimado).
func forget(cell: Vector2i) -> void:
	if _props.erase(cell):
		for row in _rows:
			row.queue_redraw()

func _large(prop: String) -> bool:
	return prop in ["palm_tree", "dead_tree"]
