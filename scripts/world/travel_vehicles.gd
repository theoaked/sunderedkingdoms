extends Node2D
## Veículos das paradas de viagem.
##
## Nascem quando o overworld entra na árvore, a partir dos metadados
## `travel_net`, `travel_stop` e `arrive_cell` do NPC de cada parada. O
## gerador do mundo não precisa saber deles: se a parada mudar de lugar, o
## veículo procura outra vaga. A escolha é determinística para um mesmo mapa.
##
##  - Carroça/trenó: base de 3 × 1 células, em terreno livre ao lado da rua,
##    sem fechar passagem, porta, ronda, saída, NPC ou célula de chegada.
##  - Barco: base de 4 × 2 células só de água, na margem ou no cais mais
##    próximo a pé. Se ficar longe do barqueiro, uma placa de âncora marca o
##    embarque e setas pintadas no chão levam até o casco.
##
## A arte vem de tools/build_vehicles.py. Parada sem arte própria (vilarejo
## futuro) usa a do bioma, em BIOME_ART.
const Depth := preload("res://scripts/world/depth_order.gd")
const SHEET := preload("res://assets/tiles/vehicles.png")
const META_PATH := "res://assets/tiles/vehicles.json"
const TILE := 32
const BIOME_ART := {
	"cart": {"forest": "bastiao", "plains": "altarrubra", "desert": "solmorto", "snow": "fortefrio"},
	"boat": {"forest": "porto_bruma", "plains": "porto_bruma", "desert": "enseada", "snow": "cabo_gelado"},
}
## Raio (células) em que a carroça procura vaga em volta do NPC.
const CART_RADIUS := 11
## Área visível em volta da chegada, em pixels do mapa (janela 1280 × 720,
## zoom 2, menos as barras).
const ARRIVAL_VIEW := Vector2(560, 290)
## Passos a pé até a margem mais distante aceita para um barco.
const SHORE_STEPS := 90
## Barco a mais de tantas células do barqueiro ganha placa e setas.
const FAR_BOAT := 14
const ARROW_STEP := 6
## Transparência do veículo enquanto o jogador está escondido atrás dele.
const HIDDEN_ALPHA := 0.45
const SIDES := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
## Chão de circulação: carroça estaciona ao lado, nunca em cima.
const STREETS := ["paving", "road_", "sandstone_floor", "dirt", "snow_path", "dock", "wood_"]

## "rede/parada" -> {node, base: Rect2i, art: Rect2, sprite, sign, path}
var vehicles := {}
var _meta := {}
var _ground: TileMapLayer
var _objects: TileMapLayer
## Células que nenhuma base pode ocupar (NPC, chegada, ronda, porta, saída).
var _reserved := {}
## Células que a arte não deve encobrir.
var _visible := {}
## Memória das consultas ao terreno, só durante a montagem.
var _solids := {}
## Vagas já escolhidas nesta sessão. A busca só depende do mapa e das células
## reservadas; refazê-la a cada volta de dungeon custava uns 0,2 s.
static var _found := {}
static var _found_for := 0
var _arrows: Array[Dictionary] = []
var _ropes: Array[PackedVector2Array] = []
var _marks := Node2D.new()

func setup(map: Node2D, relief: Node, life: Node) -> void:
	add_to_group("travel_vehicles")
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_meta = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	_ground = relief.ground
	_objects = relief.objects
	_marks.z_index = -1
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	# A nova silhueta altera a escolha de vaga. Preserve os acessos das missoes.
	var layout := preload("res://scripts/world/prop_layout.gd").new()
	_reserved.merge(layout.anchors(map.map_id))
	var stops: Array[Node2D] = []
	for n in map.get_children():
		if not n is Node2D:
			continue
		var cell := _cell(n.position)
		if n is NPC:
			_keep(cell, 1)
			_visible[cell] = true
			if n.has_meta("travel_net"):
				stops.append(n)
				var arrive: Vector2i = n.get_meta("arrive_cell", cell)
				_keep(arrive, 1)
				_visible[arrive] = true
		elif n is MapExit:
			_keep(cell, 2)
			_visible[cell] = true
		elif n is StaticBody2D or n is Marker2D:
			_keep(cell, 1)
	for cell: Vector2i in relief.passage_cells():
		_keep(cell, 0)
		_visible[cell] = true
	for walker in life._people:
		for cell: Vector2i in walker.stops:
			_keep(cell, 0)
	var terrain := hash([hash(_ground.tile_map_data), hash(_objects.tile_map_data), hash(_reserved), hash(_visible)])
	if terrain != _found_for:
		_found_for = terrain
		_found.clear()
	for npc in stops:
		_place(npc)
	_solids.clear()
	_marks.queue_redraw()

## Só a arte clareia, e só quando encobre o jogador.
func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var body := Rect2(player.global_position - Vector2(10, 24), Vector2(20, 34))
	for key: String in vehicles:
		var v: Dictionary = vehicles[key]
		var behind: bool = player.global_position.y < v["node"].global_position.y \
			and (v["art"] as Rect2).grow(-6).intersects(body)
		var art: Sprite2D = v["node"].get_node("Art")
		art.self_modulate.a = move_toward(art.self_modulate.a, HIDDEN_ALPHA if behind else 1.0, delta * 4.0)

## Resultado de uma busca, guardado enquanto o terreno for o mesmo.
func _once(key: String, search: Callable) -> Variant:
	if not _found.has(key):
		_found[key] = search.call()
	return _found[key]

func _cell(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori(pos.y / TILE))

func _keep(cell: Vector2i, grow: int) -> void:
	for y in range(-grow, grow + 1):
		for x in range(-grow, grow + 1):
			_reserved[cell + Vector2i(x, y)] = true

func _name_at(layer: TileMapLayer, cell: Vector2i) -> String:
	var data := layer.get_cell_tile_data(cell)
	return String(data.get_custom_data("name")) if data else ""

func _solid(cell: Vector2i) -> bool:
	if not _solids.has(cell):
		_solids[cell] = _is_solid(cell)
	return _solids[cell]

func _is_solid(cell: Vector2i) -> bool:
	var data := _ground.get_cell_tile_data(cell)
	if data == null or data.get_collision_polygons_count(0) > 0:
		return true
	data = _objects.get_cell_tile_data(cell)
	return data != null and data.get_collision_polygons_count(0) > 0

func _water(cell: Vector2i) -> bool:
	var key := _name_at(_ground, cell)
	return key.begins_with("sea_") or "water" in key

func _street(cell: Vector2i) -> bool:
	var key := _name_at(_ground, cell)
	return STREETS.any(func(p: String) -> bool: return key.begins_with(p))

func _sprite_for(net: String, stop: String, npc: Node2D) -> String:
	var key := "%s_%s" % [net, stop]
	if _meta["sprites"].has(key):
		return key
	var biome := WorldRegions.biome(WorldRegions.region_at("overworld", _cell(npc.position)))
	return "%s_%s" % [net, BIOME_ART[net].get(biome, BIOME_ART[net]["plains"])]

func _place(npc: Node2D) -> void:
	var net := String(npc.get_meta("travel_net"))
	var stop := String(npc.get_meta("travel_stop", ""))
	if not BIOME_ART.has(net):
		return
	var sprite := _sprite_for(net, stop, npc)
	var info: Dictionary = _meta["sprites"][sprite]
	var size := Vector2i(int(info["base"][0]), int(info["base"][1]))
	var at := _cell(npc.position)
	var arrive: Vector2i = npc.get_meta("arrive_cell", at)
	var entry := {"sprite": sprite, "npc": npc, "path": [] as Array[Vector2i]}
	var search := _find_berth.bind(arrive, at, size, info) if net == "boat" else _find_bay.bind(at, arrive, size, info)
	var found: Dictionary = _once("%s/%s" % [net, stop], search)
	if found.is_empty():
		push_warning("Parada %s/%s sem vaga para o veículo" % [net, stop])
		return
	entry.merge(found, true)
	entry["node"] = _spawn(sprite, entry["base"])
	entry["art"] = _art(info, entry["base"])
	vehicles["%s/%s" % [net, stop]] = entry
	_claim(entry["base"])
	_cover(entry["art"], entry["base"])
	if net == "boat":
		_moor(entry, at, arrive)

## Peças soltas não ficam escondidas atrás do desenho.
func _cover(art: Rect2, base: Rect2i) -> void:
	art = art.grow(-8)
	var c0 := _cell(art.position)
	_claim(Rect2i(c0, Vector2i(_cell(art.end).x + 1, base.end.y - 1) - c0))

func _claim(base: Rect2i) -> void:
	for y in range(base.position.y, base.end.y):
		for x in range(base.position.x, base.end.x):
			_reserved[Vector2i(x, y)] = true

func _pivot(base: Rect2i) -> Vector2:
	return Vector2(base.position.x * TILE + base.size.x * TILE / 2.0, base.end.y * TILE)

## Pixels opacos do desenho, em coordenadas do mapa.
func _art(info: Dictionary, base: Rect2i) -> Rect2:
	var a: Array = info["art"]
	return Rect2(_pivot(base) + Vector2(a[0], a[1]), Vector2(a[2], a[3]))

func _spawn(sprite: String, base: Rect2i) -> StaticBody2D:
	var index := int(_meta["sprites"][sprite]["index"])
	var frame := Vector2(_meta["frame"][0], _meta["frame"][1])
	var pivot := Vector2(_meta["pivot"][0], _meta["pivot"][1])
	var body := StaticBody2D.new()
	body.name = sprite.to_pascal_case()
	body.collision_layer = 1
	body.collision_mask = 0
	# Ordena pela célula sudeste da base, como as fileiras do cenário: quem
	# está ao norte fica atrás da lona, quem está ao sul, na frente.
	body.position = Vector2(_pivot(base).x, Depth.sort_y(base.end - Vector2i.ONE))
	var ground_line := Vector2(0, _pivot(base).y - body.position.y)
	var art := Sprite2D.new()
	art.name = "Art"
	art.texture = SHEET
	art.region_enabled = true
	art.region_rect = Rect2(Vector2(index % int(_meta["columns"]), index / int(_meta["columns"])) * frame, frame)
	art.centered = false
	art.offset = ground_line - pivot
	body.add_child(art)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(base.size * TILE)
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = ground_line - Vector2(0, shape.size.y / 2.0)
	body.add_child(col)
	add_child(body)
	return body

# --- carroça -------------------------------------------------------------------

## Melhor vaga em volta do NPC: {base} ou {}.
func _find_bay(at: Vector2i, arrive: Vector2i, size: Vector2i, info: Dictionary) -> Dictionary:
	var best := {}
	var best_score := INF
	for y in range(at.y - CART_RADIUS, at.y + CART_RADIUS + 1):
		for x in range(at.x - CART_RADIUS - size.x, at.x + CART_RADIUS + 1):
			var base := Rect2i(Vector2i(x, y), size)
			# A distância sozinha já perde da melhor vaga: nem avalia.
			if _bay_distance(base, at) >= best_score or not _bay_free(base):
				continue
			var score := _bay_score(base, at, arrive, info)
			if score < best_score and _keeps_ways(base):
				best_score = score
				best = {"base": base}
	return best

func _bay_free(base: Rect2i) -> bool:
	for y in range(base.position.y, base.end.y):
		for x in range(base.position.x, base.end.x):
			var cell := Vector2i(x, y)
			if _reserved.has(cell) or _solid(cell) or _street(cell) or _water(cell) \
					or not _name_at(_objects, cell).is_empty():
				return false
	return true

func _bay_distance(base: Rect2i, at: Vector2i) -> float:
	return (Vector2(base.position) + Vector2(base.size - Vector2i.ONE) / 2.0).distance_to(Vector2(at)) * 2.0

func _bay_score(base: Rect2i, at: Vector2i, arrive: Vector2i, info: Dictionary) -> float:
	var score := _bay_distance(base, at)
	# Perto da rua: é de lá que a carroça parte.
	var street := false
	for x in range(base.position.x, base.end.x):
		for d in [1, 2]:
			street = street or _street(Vector2i(x, base.position.y - d)) or _street(Vector2i(x, base.end.y - 1 + d))
	if not street:
		score += 8.0
	# Não cobre pessoas, portas nem a chegada; evita se sobrepor a paredes,
	# árvores e móveis.
	var art := _art(info, base)
	# Inteira na tela de quem chega, sem ficar sob as barras.
	if not Rect2(Vector2(arrive * TILE) + Vector2(16, 16) - ARRIVAL_VIEW / 2.0, ARRIVAL_VIEW).encloses(art):
		score += 20.0
	var c0 := _cell(art.position)
	var c1 := _cell(art.end - Vector2.ONE)
	for y in range(c0.y, base.end.y):
		for x in range(c0.x, c1.x + 1):
			var cell := Vector2i(x, y)
			if _visible.has(cell):
				score += 30.0
			elif _solid(cell):
				score += 4.0
	# Copas logo ao sul encobririam as rodas.
	for y in range(base.end.y, base.end.y + 2):
		for x in range(base.position.x - 1, base.end.x + 1):
			if not _name_at(_objects, Vector2i(x, y)).is_empty():
				score += 12.0 if y == base.end.y else 3.0
	for x in [base.position.x - 1, base.end.x]:
		if _solid(Vector2i(x, base.end.y - 1)):
			score += 12.0
	return score

## As células livres em volta da base continuam ligadas entre si sem ela.
func _keeps_ways(base: Rect2i) -> bool:
	var area := base.grow(4)
	var ring: Array[Vector2i] = []
	var around := base.grow(1)
	for y in range(around.position.y, around.end.y):
		for x in range(around.position.x, around.end.x):
			var cell := Vector2i(x, y)
			if not base.has_point(cell) and not _solid(cell):
				ring.append(cell)
	if ring.is_empty():
		return false
	var seen := {ring[0]: true}
	var queue: Array[Vector2i] = [ring[0]]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in SIDES:
			var n := c + d
			if area.has_point(n) and not base.has_point(n) and not seen.has(n) and not _solid(n):
				seen[n] = true
				queue.append(n)
	return ring.all(func(c: Vector2i) -> bool: return seen.has(c))

# --- barco ---------------------------------------------------------------------

## Anda da chegada até a primeira margem com espaço para o casco.
## Devolve {base, shore, path} (path = da chegada à margem).
func _find_berth(from: Vector2i, at: Vector2i, size: Vector2i, info: Dictionary) -> Dictionary:
	var came := {from: from}
	var steps := {from: 0}
	var queue: Array[Vector2i] = [from]
	var head := 0
	var best := {}
	var best_score := INF
	var limit := SHORE_STEPS
	while head < queue.size():
		var c := queue[head]
		head += 1
		if steps[c] > limit:
			break
		for d: Vector2i in SIDES:
			var n := c + d
			if came.has(n):
				continue
			if _water(n):
				for base: Rect2i in _berths(n, d, size):
					var score := float(steps[c]) + _berth_score(base, info)
					if score < best_score:
						if best.is_empty():
							limit = mini(limit, int(steps[c]) + 8)
						best_score = score
						best = {"base": base, "shore": c}
			elif not _solid(n):
				came[n] = c
				steps[n] = int(steps[c]) + 1
				queue.append(n)
	if best.is_empty():
		return {}
	var path: Array[Vector2i] = []
	var c: Vector2i = best["shore"]
	while c != from:
		path.push_front(c)
		c = came[c]
	best["path"] = path
	return best

## Posições do casco encostadas na célula de água `n`, vindo de `dir`.
func _berths(n: Vector2i, dir: Vector2i, size: Vector2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for slide in range(size.x if dir.y != 0 else size.y):
		var p := n
		if dir.y != 0:
			p += Vector2i(-slide, 0 if dir.y > 0 else 1 - size.y)
		else:
			p += Vector2i(0 if dir.x > 0 else 1 - size.x, -slide)
		var base := Rect2i(p, size)
		var free := true
		for y in range(base.position.y, base.end.y):
			for x in range(base.position.x, base.end.x):
				free = free and _water(Vector2i(x, y)) and _name_at(_objects, Vector2i(x, y)).is_empty() \
					and not _reserved.has(Vector2i(x, y))
		if free:
			out.append(base)
	return out

func _berth_score(base: Rect2i, info: Dictionary) -> float:
	var score := 0.0
	var art := _art(info, base)
	var c0 := _cell(art.position)
	var c1 := _cell(art.end - Vector2.ONE)
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var cell := Vector2i(x, y)
			if _visible.has(cell):
				score += 30.0
			elif not _water(cell):
				# Vela e mastro sobre a areia ou o cais escondem quem passa.
				score += 0.4
	# Folga entre a proa/popa e a terra.
	for y in range(base.position.y, base.end.y):
		for x in [base.position.x - 1, base.end.x]:
			if not _water(Vector2i(x, y)):
				score += 1.0
	return score

## Amarra o casco e, se ele ficou longe do barqueiro, sinaliza o caminho.
func _moor(entry: Dictionary, at: Vector2i, arrive: Vector2i) -> void:
	var base: Rect2i = entry["base"]
	var path: Array = entry["path"]
	var shore: Vector2i = entry["shore"]
	var post := "buoy" if entry["sprite"] == "boat_enseada" else "bollard"
	var toward := shore.clamp(base.position, base.end - Vector2i.ONE)
	var spot: Vector2i = _once("post %s" % base, _free_near.bind(shore, 3, path, toward, post))
	if spot != shore:
		_spawn(post, Rect2i(spot, Vector2i.ONE))
		_reserved[spot] = true
		var from := _pivot(Rect2i(spot, Vector2i.ONE)) + Vector2(0, -14)
		var hull := Rect2(base.position * TILE, base.size * TILE).grow(-12)
		var to := from.clamp(hull.position, hull.end)
		var sag := (from + to) / 2.0 + Vector2(0, 7)
		var rope := PackedVector2Array()
		for i in 9:
			rope.append(from.lerp(sag, i / 8.0).lerp(sag.lerp(to, i / 8.0), i / 8.0).round())
		_ropes.append(rope)
	entry["far"] = path.size() > FAR_BOAT
	if not entry["far"]:
		return
	var sign_cell: Vector2i = _once("sign %s" % base, _free_near.bind(arrive, 3, path, arrive, "sign_anchor"))
	if sign_cell != arrive:
		entry["sign"] = _spawn("sign_anchor", Rect2i(sign_cell, Vector2i.ONE))
		_reserved[sign_cell] = true
		_label(entry["sign"], Lang.t("Embarque →") if shore.x > at.x else Lang.t("← Embarque"))
	for i in range(3, path.size() - 1, ARROW_STEP):
		_arrows.append({"cell": path[i], "dir": Vector2i(path[i + 1]) - Vector2i(path[i])})

## Célula seca e livre até `radius` de `cell`, fora do caminho e o mais perto
## possível de `toward`; `cell` se não houver.
func _free_near(cell: Vector2i, radius: int, path: Array, toward: Vector2i, sprite: String) -> Vector2i:
	var best := cell
	var best_d := INF
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var c := cell + Vector2i(x, y)
			if c in path or not _bay_free_prop(c) or not _keeps_ways(Rect2i(c, Vector2i.ONE)):
				continue
			# De preferência fora da rua.
			var d := Vector2(c - toward).length_squared() + (6.0 if _street(c) and not _name_at(_ground, c).begins_with("dock") else 0.0)
			# Nem na frente de casas, muros e árvores: a placa some no desenho.
			var art := _art(_meta["sprites"][sprite], Rect2i(c, Vector2i.ONE))
			for dy in range(_cell(art.position).y, c.y + 1):
				for dx in range(_cell(art.position).x, _cell(art.end).x + 1):
					if _solid(Vector2i(dx, dy)) and not _water(Vector2i(dx, dy)):
						d += 8.0
			if d < best_d:
				best_d = d
				best = c
	return best

func _bay_free_prop(cell: Vector2i) -> bool:
	return not _reserved.has(cell) and not _solid(cell) and not _water(cell) \
		and _name_at(_objects, cell).is_empty()

func _label(node: Node2D, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color("f3e6c4"))
	label.add_theme_color_override("font_outline_color", Color("251a1c"))
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(100, 16)
	label.position = Vector2(-50, -74)
	label.z_index = 1
	node.add_child(label)

func _draw_marks() -> void:
	for rope in _ropes:
		_marks.draw_polyline(rope, Color("2a1a20"), 3.0)
		_marks.draw_polyline(rope, Color("c9a873"), 1.0)
	for a in _arrows:
		var mid := Vector2(a["cell"] * TILE) + Vector2(16, 16)
		var f := Vector2(a["dir"])
		var s := Vector2(-f.y, f.x)
		for ink: Array in [[Color("2a1a20", 0.55), Vector2(1, 1)], [Color("f3dfa8", 0.9), Vector2.ZERO]]:
			var o: Vector2 = mid + ink[1]
			_marks.draw_line(o - f * 10, o + f * 3, ink[0], 4.0)
			_marks.draw_colored_polygon(PackedVector2Array([o + f * 11, o + f * 2 + s * 7, o + f * 2 - s * 7]), ink[0])
