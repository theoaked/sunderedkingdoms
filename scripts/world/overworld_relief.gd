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
const Depth := preload("res://scripts/world/depth_order.gd")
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
## Trechos de fileira à vista, reutilizados ao andar (ver depth_order.gd).
var _runs: Array[Node2D] = []
var _walls := {}
var _cliffs := {}
var _fences := {}
var _docks := {}
var _houses := {}
var _doors := {}
var _passages := {}
## Entradas de construção, só em células lógicas:
## {kind, tile, width, normal (para fora), rect (construção)}.
var entrances: Array[Dictionary] = []
var _entry_tiles := {}
var _face_at := {}
## Sombra da casa no chão da rua.
const SHADOW := Vector2(6, 5)
var _facades := {}
var _perimeter := {}
const PAVED := ["paving", "road_cobble", "sandstone_floor", "snow_path", "limestone", "crypt_floor", "obsidian"]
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
const CityPaving := preload("res://scripts/world/city_paving.gd")
const WALK_TILES := preload("res://assets/tiles/city_walks.png")
var _walks := {} # célula -> recorte da laje com as bordas expostas
## Oficina fora das capitais: usa a bancada da capital do mesmo bioma.
const WORKSHOP_SEAT := {"duna": "solmorto"}
## Plantas grandes: coluna em houses_large.png.
const LARGE_PATH := "res://assets/tiles/houses_large.png"
const LARGE_PLANS := {"inn": 0, "home": 448, "workshop": 704, "stable": 960, "tavern": 1216}
const LARGE_ROW := 320
## Prédios das cidades (build_houses.py, CIVIC): coluna em houses_civic.png.
const CIVIC := preload("res://assets/tiles/houses_civic.png")
const CIVIC_PLANS := {"shop": 0, "bank": 288, "guild": 608, "lodge": 1056, "temple": 1696,
	"tribunal": 2080, "jail": 2528, "barracks": 2912, "cottage": 3232}
const CIVIC_ROW := 384
## Salão da corte por dentro, em células (build_courts.py, `halls`).
const HALL := Vector2i(21, 14)
const HALL_FLOOR := preload("res://assets/tiles/courts_hall.png")
const FURNITURE_PATH := "res://data/house_furniture.json"
const FLAME_STEP := 0.16
const WARM := Color(1.0, 0.7, 0.36)
var _large_tex: Texture2D
var _lots: Array[Dictionary] = []    # {kind, rect, door, tex, src}
var _south_gates: Array[Vector2i] = []
var _furniture := {}                  # fileira -> faixas de móveis parados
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
const SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

func setup(tiles: Node) -> void:
	add_to_group("overworld_relief")
	ground = tiles.get_node("Ground")
	objects = tiles.get_node("Objects")
	_index_large()
	_index_houses()
	_index_facades()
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
	for npc in tiles.get_parent().get_children():
		if not npc is NPC:
			continue
		var counter := ground.local_to_map(npc.position) + Vector2i.DOWN
		if npc.npc_id.begins_with("court_"):
			var style := SEATS.find(npc.get_meta("place"))
			_halls[counter + Vector2i(-10,-2)] = style
			_displays[counter + Vector2i(0,-2)] = ""
			_court_props[counter + Vector2i(0,-2)] = Vector2(192,style*256+192)
			# Estandartes nas duas paredes do salão, entre as portas e o trono.
			for x: int in [-7, -3, 3, 7]:
				for y: int in [-3, 12]:
					_court_props[counter + Vector2i(x,y)] = Vector2(64,style*256+192)
			# O trono fica a (-32, -33) do centro da praça em todas as cidades.
			_avenues.append(counter + Vector2i(32, 23))
			_south_gates.append(counter + Vector2i(32, 41))
			_index_walks(counter + Vector2i(32,32), style)
		if _tile(objects, counter) == "market_stall":
			npc.name_label.position.y = -59
			_stalls[counter] = 6 if npc.shop_id.get_slice("_", 1) in ["forja", "armas"] else 7
	_index_furniture()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS

func _index_walks(center: Vector2i, style: int) -> void:
	var lots: Array[Rect2i] = [CityPaving.PALACE]
	for lot in _lots:
		if CityPaving.INNER.has_point(lot.rect.position - center):
			lots.append(Rect2i(lot.rect.position - center, lot.rect.size))
	var cells := CityPaving.sidewalks(lots)
	for d: Vector2i in cells:
		var cell := center + d
		var mask := 0
		for i in 4:
			var next: Vector2i = cell + SIDES[i]
			if not cells.has(d + SIDES[i]) and not _perimeter.has(next) and not _entry_tiles.has(next):
				mask |= 1 << i
		_walks[cell] = Rect2(mask*32, (style*3 + hash(cell)%3)*32, 32, 32)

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
				"tex": Sacred.TEMPLES[b.place], "src": Rect2(0,0,384,352), "style": SEATS.find(b.place)})
			_sacred.temple(self, b.place, origin, int(b.finish))
			for offset: Vector2i in Sacred.Layout.TEMPLE_SOLIDS:
				_displays[origin + offset] = ""
			for x in 2:
				for y in [-1, 0, 1]:
					_passages[door + Vector2i(x,y)] = door
			continue
		var civic: bool = CIVIC_PLANS.has(b.kind)
		var top := int(b.finish) * (CIVIC_ROW if civic else LARGE_ROW)
		var column: int = CIVIC_PLANS[b.kind] if civic else LARGE_PLANS[b.kind]
		_lots.append({"kind": b.kind, "rect": Rect2i(origin, size), "door": door, "tex": CIVIC if civic else _large_tex,
			"src": Rect2(column, top, size.x * 32, size.y * 32)})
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

## Móveis fixos: uma faixa em cada fileira da base, ordenada com as paredes.
## O objeto sólido que o gerador pintou por baixo não é desenhado.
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
			for y in range(cell.y, piece.row + 1):
				if not _furniture.has(y):
					_furniture[y] = []
				_furniture[y].append(piece)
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

func _draw_piece(canvas: CanvasItem, piece: Dictionary, rows := FurnitureArt.WHOLE) -> void:
	FurnitureArt.draw(canvas, piece.kind, piece.style, Vector2(piece.cell * 32), piece.facing,
		FurnitureArt.flame_frame(piece.kind, piece.cell), Color.WHITE, rows)

## A parte do móvel que fica na fileira `y`.
func _draw_band(canvas: CanvasItem, piece: Dictionary, y: int) -> void:
	_draw_piece(canvas, piece, FurnitureArt.band(piece.kind, piece.facing, y - piece.cell.y))

func _draw_flame(flame: Node2D) -> void:
	flame.draw_set_transform(-flame.position)
	_draw_band(flame, flame.get_meta("piece"), flame.get_meta("row"))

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
		# Luz do cômodo e janelas da fachada sul.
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
	for door: Vector2i in _doors:
		# Entre as duas lanternas, no centro do vão.
		add.call(Vector2(door * 32) + Vector2(16, 10), 64.0)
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
				add.call(Vector2(cell * 32) + Vector2(16, 6), 88.0)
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

## Cada célula de parede fica de pé na própria fileira. O desenho dela não sai da
## célula, então nenhuma parede cobre o cômodo nem a rua.
func _index_facades() -> void:
	for origin: Vector2i in _houses:
		var src: Rect2 = _houses[origin]
		var door: Vector2i = origin + ENTRIES[int(src.position.x / 192)]
		_add_entrance("house", door, 1, _doors[door], Rect2i(origin, Vector2i(src.size / 32)))
	for lot in _lots:
		_add_entrance(lot.kind, lot.door, 2 if lot.kind == "temple" else 1, Vector2i.DOWN, lot.rect)
	for origin: Vector2i in _houses:
		var src: Rect2 = _houses[origin]
		_facade(origin, src, HOUSES, src.size.y == 192)
	for lot in _lots:
		_facade(lot.rect.position, lot.src, lot.tex, false)

func _add_entrance(kind: String, tile: Vector2i, width: int, normal: Vector2i, rect: Rect2i) -> void:
	entrances.append({"kind": kind, "tile": tile, "width": width, "normal": normal, "rect": rect})
	for i in width:
		_entry_tiles[tile + Vector2i(i, 0)] = true

func _facade(origin: Vector2i, src: Rect2, tex: Texture2D, wing: bool) -> void:
	var size := Vector2i(src.size / 32)
	for y in size.y:
		var start := 2 if wing and y >= 4 else 0
		for x in range(start, size.x):
			var cell := origin + Vector2i(x,y)
			var south := y == size.y-1 or (wing and y == 3 and x <= 2)
			if not south and y != 0 and x != start and x != size.x-1:
				if _inner_wall(cell):
					_stand(cell, tex, src.position + Vector2(x,y)*32)
				continue
			# A leste e a oeste a parede é estreita, e a rua de lá aparece ao lado.
			var outside := Vector2i.RIGHT if x == size.x-1 else (Vector2i.LEFT if x == start else (Vector2i.DOWN if south else Vector2i.UP))
			_perimeter[cell] = cell + outside
			if not _entry_tiles.has(cell):
				_stand(cell, tex, src.position + Vector2(x,y)*32)

## Põe de pé o recorte de parede de uma célula.
func _stand(cell: Vector2i, tex: Texture2D, uv: Vector2) -> void:
	if not _facades.has(cell.y):
		_facades[cell.y] = []
	var face := {"cell": cell, "tex": tex, "src": uv}
	_facades[cell.y].append(face)
	_face_at[cell] = face

func _inner_wall(cell: Vector2i) -> bool:
	return _tile(ground, cell).trim_suffix("_0").trim_suffix("_1") in HOUSE_WALLS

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
				if not other.begins_with(key) and not _perimeter.has(cell + SIDES[side]):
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
			if _walks.has(cell):
				_edges_by_cell[cell] = "sidewalk"
			elif STYLES.has(key):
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
			elif not _walks.has(cell) and (hash(cell) & 7) == 0:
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
	_place_runs()
	var used := 0
	for piece in _lit:
		if not _area.has_point(piece.cell):
			continue
		for y in range(piece.cell.y, piece.row + 1):
			if used == _flames.size():
				var flame := Node2D.new()
				flame.draw.connect(_draw_flame.bind(flame))
				_flames.append(flame)
				add_child(flame)
			_flames[used].position = Vector2(piece.cell.x * 32, Depth.sort_y(Vector2i(piece.cell.x, y)))
			_flames[used].set_meta("piece", piece)
			_flames[used].set_meta("row", y)
			_flames[used].visible = true
			_flames[used].queue_redraw()
			used += 1
	for i in range(used, _flames.size()):
		_flames[i].visible = false
	_floor.queue_redraw()

## Um nó por trecho de cada fileira à vista, de cima para baixo.
func _place_runs() -> void:
	var used := 0
	for y in range(_area.position.y, _area.end.y):
		for run in Depth.runs(_row_items(y)):
			used = _place_run(used, run, Depth.sort_y(Vector2i(run.from, y)))
	for i in range(used, _runs.size()):
		_runs[i].visible = false

func _place_run(used: int, run: Dictionary, sort_y: float) -> int:
	if used == _runs.size():
		var node := Node2D.new()
		node.draw.connect(func() -> void: Depth.draw_run(node, node.get_meta("run")))
		_runs.append(node)
		add_child(node)
	_runs[used].position.y = sort_y
	_runs[used].set_meta("run", run)
	_runs[used].visible = true
	_runs[used].queue_redraw()
	return used + 1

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

## Repete o chão de `from` na parte `part` de `cell`.
func _copy_floor(cell: Vector2i, from: Vector2i, part := Rect2(0, 0, 32, 32)) -> void:
	if _walks.has(from):
		var src: Rect2 = _walks[from]
		# A faixa sob a fachada prolonga a laje, sem repetir o meio-fio.
		_floor.draw_texture_rect_region(WALK_TILES, Rect2(Vector2(cell*32)+part.position, part.size),
			Rect2(Vector2(0,src.position.y)+part.position, part.size))
		return
	var source := ground.get_cell_source_id(from)
	if source < 0:
		return
	_floor.draw_texture_rect_region(WORLD if source == 0 else BIOMES, Rect2(Vector2(cell * 32) + part.position, part.size),
		Rect2(Vector2(ground.get_cell_atlas_coords(from) * 32) + part.position, part.size))

func _draw_floor() -> void:
	# Restore street beneath the exposed margins without writing to Ground.
	for cell: Vector2i in _perimeter:
		if _area.has_point(cell):
			_copy_floor(cell, _perimeter[cell])
	for cell: Vector2i in _accents:
		var seed_value := hash(cell)
		var offset := Vector2((seed_value >> 8) % 10 - 5, (seed_value >> 12) % 10 - 5)
		var width := -32 if seed_value & 64 else 32
		_floor.draw_texture_rect_region(ATLAS, Rect2(Vector2(cell * 32) + offset, Vector2(width, 32)),
			Rect2(_accents[cell] * 32, 512, 32, 32))
	for cell: Vector2i in _edges_by_cell:
		if _walks.has(cell):
			_floor.draw_texture_rect_region(WALK_TILES, Rect2(Vector2(cell*32), Vector2(32,32)), _walks[cell])
		else:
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
		# A muralha não cobre a célula inteira nas pontas nem nos lados.
		var biome := int(_walls[cell])
		if biome == 4:
			biome = 2
		var terrain := WORLD if biome == 0 else BIOMES
		_floor.draw_texture_rect_region(terrain, Rect2(Vector2(cell*32), Vector2(32,32)),
			Rect2(CORNER_UV[biome], Vector2(32,32)))
		# De cada lado da muralha continua o chão vizinho.
		for side in 2:
			var beside: Vector2i = cell + [Vector2i.LEFT, Vector2i.RIGHT][side]
			if not _walls.has(beside):
				_copy_floor(cell, beside, Rect2(side * 16, 0, 16, 32))
	for cell: Vector2i in _walls:
		Art.draw_piece(_floor, cell, _walls[cell], Art.Piece.WALL, Art.connections(_walls,cell), true)
	for cell: Vector2i in _fences:
		Art.draw_piece(_floor, cell, _fences[cell], Art.Piece.FENCE, Art.connections(_fences,cell), true)
	for cell: Vector2i in _cliffs:
		Art.draw_mass(_floor, _cliffs, cell, _cliffs[cell])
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
		var shadow := Rect2(target.position + SHADOW, target.size)
		_floor.draw_texture_rect_region(HOUSES, shadow, src, Color(0.08,0.06,0.14,0.28))
		_floor.draw_texture_rect_region(HOUSES, target, src)
	if _large_tex:
		for b in _lots:
			var target := Rect2(Vector2(b.rect.position * 32), b.src.size)
			if _area.intersects(b.rect):
				_floor.draw_texture_rect_region(b.tex, Rect2(target.position + SHADOW, target.size), b.src, Color(0.08,0.06,0.14,0.28))
				_floor.draw_texture_rect_region(b.tex, target, b.src)
	for gate in _south_gates:
		_draw_avenue(gate, true)
	for piece in _rugs:
		if _area.has_point(piece.cell):
			_draw_piece(_floor, piece)
	for cell: Vector2i in _props:
		var prop: String = _props[cell]
		if TREES.has(prop) or _large(prop):
			var surface := _tile(ground, cell).trim_suffix("_0").trim_suffix("_1")
			if surface in PAVED:
				_piece(_floor, Vector2(cell * 32), 2 + posmod(hash(cell),3), 11)
			_piece(_floor, Vector2(cell * 32), 1 if TREES.has(prop) else 2, 7)
		elif not Art.ITEMS.has(prop):
			_piece(_floor, Vector2(cell * 32), 3, 7)

## Tudo o que fica de pé na fileira `y`. A ordem entre as peças é só a de
## `Depth.key`.
func _row_items(y: int) -> Array:
	var items := []
	for face: Dictionary in _facades.get(y, []):
		if _area.has_point(face.cell):
			items.append(Depth.item(face.cell.x, face.cell.x, Depth.Layer.WALL, _draw_face.bind(face)))
	for piece: Dictionary in _furniture.get(y, []):
		if piece.cell.x >= _area.position.x - 1 and piece.cell.x < _area.end.x:
			var east: int = piece.cell.x + FurnitureArt.size(piece.kind, piece.facing).x - 1
			items.append(Depth.item(piece.cell.x, east, Depth.Layer.PROP, _draw_band.bind(piece, y)))
	for x in range(_area.position.x, _area.end.x):
		var cell := Vector2i(x, y)
		if _walls.has(cell):
			items.append(Depth.item(x, x, Depth.Layer.WALL, _draw_wall.bind(cell)))
		elif _fences.has(cell):
			items.append(Depth.item(x, x, Depth.Layer.WALL, _draw_fence.bind(cell)))
		# O estandarte herda a célula da parede em que está pendurado.
		if _court_props.has(cell):
			items.append(Depth.item(x, x, Depth.Layer.HANGING, _draw_court.bind(cell)))
		if _props.has(cell):
			items.append(Depth.item(x, x, Depth.Layer.PROP, _draw_prop.bind(cell)))
	return items

func _draw_face(row: Node2D, face: Dictionary) -> void:
	row.draw_texture_rect_region(face.tex, Rect2(Vector2(face.cell * 32), Vector2(32, 32)), Rect2(face.src, Vector2(32, 32)))

func _draw_wall(row: Node2D, cell: Vector2i) -> void:
	var mask := Art.connections(_walls, cell)
	var base := Vector2(cell * 32)
	Art.draw_piece(row, cell, _walls[cell], Art.Piece.WALL, mask)
	if mask in [5,10] and _walls[cell] != 4:
		var axis := Vector2.DOWN if mask == 5 else Vector2.RIGHT
		for shift in ([0, 16] if mask == 5 else [-8, 8]):
			Art.draw_item(row, base + axis * shift, "merlon", _walls[cell])
	if mask in [1,2,4,8] and _walls[cell] != 4:
		var tower := "gate_e" if mask == 2 else "gate_s" if mask == 4 else "wall_end"
		Art.draw_item(row, base, tower, _walls[cell])

func _draw_fence(row: Node2D, cell: Vector2i) -> void:
	Art.draw_piece(row, cell, _fences[cell], Art.Piece.FENCE, Art.connections(_fences,cell))

func _draw_court(row: Node2D, cell: Vector2i) -> void:
	var uv: Vector2 = _court_props[cell]
	var extent := Vector2(96,64) if uv.x == 192 else Vector2(64,64)
	var pivot := Vector2(36,29) if uv.x == 192 else Vector2(16,26)
	row.draw_texture_rect_region(COURTS, Rect2(Vector2(cell*32)-pivot, extent), Rect2(uv,extent))

func _draw_prop(row: Node2D, cell: Vector2i) -> void:
	var p := Vector2(cell * 32)
	var prop: String = _props[cell]
	if prop == "statue":
		_sacred.draw_statue(row, cell)
	elif Art.ITEMS.has(prop):
		var key := "forge" if prop == "market_stall" and _stalls.get(cell, 7) == 6 else prop
		Art.draw_item(row, p, key, Art.style_for(cell), _stalls.has(cell))
	elif TREES.has(prop):
		var col: int = TREES[prop]
		if col < 4 and hash(cell) & 1:
			col = (col + 2) % 4
		_piece(row, p - Vector2(0, 17), col, 6)
	elif _large(prop):
		_piece(row, p - Vector2(0, 17), 0 if prop == "palm_tree" else 1, 11)
	elif DETAILS.has(prop):
		_piece(row, p, DETAILS[prop], 10)
	else:
		var tex := WORLD if objects.get_cell_source_id(cell) == 0 else BIOMES
		var src := Rect2(Vector2(objects.get_cell_atlas_coords(cell) * 32), Vector2(32, 32))
		row.draw_texture_rect_region(tex, Rect2(p, Vector2(32,32)), src)

## O objeto da célula saiu do mapa (arbusto queimado).
func forget(cell: Vector2i) -> void:
	if _props.erase(cell):
		_place_runs()

func _large(prop: String) -> bool:
	return prop in ["palm_tree", "dead_tree"]
