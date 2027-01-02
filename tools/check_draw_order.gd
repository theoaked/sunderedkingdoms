extends SceneTree
## Ordem de desenho do cenário (scripts/world/depth_order.gd):
##  - nenhuma peça de pé cobre outra que está a leste ou ao sul dela (conta os
##    pixels opacos em comum nas cidades e vilas);
##  - a base opaca de cada móvel, árvore e objeto termina na célula dela;
##  - a parede fica na própria célula: nunca cobre móvel ao norte nem é coberta;
##  - o que pende da parede vem logo depois dela e antes do vizinho a leste;
##  - o clique no alto de uma parede ou árvore vale pela célula do chão;
##  - nas masmorras, objeto e criatura dividem a mesma ordenação.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_draw_order.gd -- --save-path=<tmp>/

var _oks := 0
var _fails := 0
var _images := {}
var _depth: GDScript
var _art: GDScript
var _furniture: GDScript

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if ok:
		_oks += 1
	else:
		_fails += 1
		printerr("FALHOU: ", what)

func _run() -> void:
	_depth = load("res://scripts/world/depth_order.gd")
	_art = load("res://scripts/world/architecture.gd")
	_furniture = load("res://scripts/world/furniture_art.gd")
	_check_rule()
	_check_anchors()
	var world := (load("res://scenes/world/world_overworld.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var relief := world.get_node("OverworldRelief")
	relief.set_process(false)
	_check_overworld(relief)
	_check_hanging(relief)
	_check_picking(relief)
	world.free()
	for id in ["dg_tumba", "cave"]:
		await _check_dungeon(id)
	print("check_draw_order: %d ok, %d falha(s)" % [_oks, _fails])
	quit(1 if _fails else 0)

func _check_rule() -> void:
	for cell in [Vector2i(-550, -290), Vector2i(0, 0), Vector2i(780, 290)]:
		var at: float = PackedFloat32Array([_depth.sort_y(cell)])[0]
		_check(at > PackedFloat32Array([_depth.sort_y(cell + Vector2i.LEFT)])[0], "%s depois do vizinho a oeste" % cell)
		_check(at > PackedFloat32Array([_depth.sort_y(Vector2i(780, cell.y - 1))])[0], "%s depois da fileira ao norte" % cell)
		_check(at > cell.y * 32 + 16 and at < (cell.y + 1) * 32 + 16, "%s cobre a própria fileira, não a de baixo" % cell)
	_check(_depth.key(4, _depth.Layer.HANGING) > _depth.key(4, _depth.Layer.WALL)
		and _depth.key(4, _depth.Layer.HANGING) < _depth.key(5, _depth.Layer.WALL), "pendurado entre a parede dele e a próxima")

# ------------------------------------------------------------------ âncoras

func _image(tex: Texture2D) -> Image:
	if not _images.has(tex):
		var image := tex.get_image()
		if image.is_compressed():
			image.decompress()
		_images[tex] = image
	return _images[tex]

## Canto sudeste dos pixels opacos (a sombra é translúcida), a partir da célula.
func _foot(tex: Texture2D, src: Rect2, offset: Vector2) -> Vector2:
	var out := Vector2(-INF, -INF)
	var image := _image(tex)
	for y in int(src.size.y):
		for x in int(src.size.x):
			if image.get_pixel(int(src.position.x) + x, int(src.position.y) + y).a > 0.9:
				out = out.max(offset + Vector2(x + 1, y + 1))
	return out

func _check_anchors() -> void:
	for kind: String in _furniture.kinds():
		for facing: String in _furniture.FACINGS:
			var f: Array = _furniture._frame(kind, "bastiao", facing, 0)
			var base := Vector2(_furniture.size(kind, facing) * 32)
			var foot := _foot(_furniture._sheet, Rect2(f[0], f[1], f[2], f[3]), Vector2(f[4], f[5]))
			_check(foot.x <= base.x + 5 and foot.y <= base.y and foot.x > base.x - 14 and foot.y > base.y - 14,
				"base de %s/%s no canto sudeste (%s de %s)" % [kind, facing, foot, base])
	var atlas: Texture2D = load("res://assets/tiles/relief.png")
	for at in [Vector2i(0,6), Vector2i(1,6), Vector2i(2,6), Vector2i(3,6), Vector2i(4,6), Vector2i(5,6), Vector2i(0,11), Vector2i(1,11)]:
		var foot := _foot(atlas, Rect2(at * 64, Vector2(64, 64)), Vector2(-16, -33))
		_check(foot.x > 16 and foot.x <= 38 and foot.y > 18 and foot.y <= 32, "tronco de %s na célula (%s)" % [at, foot])

# ------------------------------------------------------------------ mundo aberto

## Recortes desenhados por uma peça da fileira: [textura, recorte, destino].
func _parts(relief: Node, i: Dictionary, y: int) -> Array:
	var draw: Callable = i.draw
	var arg: Variant = draw.get_bound_arguments()[0]
	match String(draw.get_method()):
		"_draw_face":
			return [[arg.tex, Rect2(arg.src, Vector2(32, 32)), Vector2(arg.cell * 32)]]
		"_draw_band":
			var f: Array = _furniture._frame(arg.kind, arg.style, arg.facing, 0)
			var rows: Vector2 = _furniture.band(arg.kind, arg.facing, y - arg.cell.y)
			var top := maxf(f[5], rows.x)
			var size := Vector2(f[2], minf(f[5] + f[3], rows.y) - top)
			return [[_furniture._sheet, Rect2(Vector2(f[0], f[1] + top - f[5]), size), Vector2(arg.cell * 32) + Vector2(f[4], top)]] if size.y > 0 else []
	return []

func _overlap(a: Array, b: Array) -> int:
	var shared := Rect2i(Rect2(a[2], a[1].size).intersection(Rect2(b[2], b[1].size)))
	var n := 0
	for y in range(shared.position.y, shared.end.y):
		for x in range(shared.position.x, shared.end.x):
			var p := Vector2(x, y)
			if _image(a[0]).get_pixelv(Vector2i(p - a[2] + a[1].position)).a > 0.9 \
					and _image(b[0]).get_pixelv(Vector2i(p - b[2] + b[1].position)).a > 0.9:
				n += 1
	return n

## Refaz a lista de desenho de cada lote e confere todos os pares que se tocam.
func _check_overworld(relief: Node) -> void:
	var pairs := 0
	var wrong := 0
	var hidden := 0
	var inner := 0
	var lots: Array[Rect2i] = []
	for b: Dictionary in relief._lots:
		lots.append(b.rect)
	for origin: Vector2i in relief._houses:
		lots.append(Rect2i(origin, Vector2i(relief._houses[origin].size / 32)))
	for lot in lots:
		relief._area = lot.grow(2)
		relief._refresh()
		var drawn: Array = []
		var nodes: Array = relief._runs.filter(func(n: Node2D) -> bool: return n.visible)
		nodes.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.y < b.position.y)
		for node: Node2D in nodes:
			var y := floori(node.position.y / 32.0)
			for i: Dictionary in node.get_meta("run").items:
				for part in _parts(relief, i, y):
					drawn.append([Vector2i(i.to, y), Vector2i(i.from, y), part, i.draw.get_method() == "_draw_face"])
		for i in drawn.size():
			for j in range(i + 1, drawn.size()):
				var under: Array = drawn[i]
				var over: Array = drawn[j]
				if not Rect2(under[2][2], under[2][1].size).intersects(Rect2(over[2][2], over[2][1].size)):
					continue
				pairs += 1
				# `over` não pode estar ao norte, nem a oeste na mesma fileira.
				if (over[0].y < under[0].y or over[0].y == under[0].y and over[0].x < under[1].x) and _overlap(under[2], over[2]) > 0:
					wrong += 1
				if over[3] and not under[3] and over[0].y > under[0].y and _overlap(under[2], over[2]) > 0:
					hidden += 1
		for y in range(lot.position.y + 1, lot.end.y - 1):
			for face: Dictionary in relief._facades.get(y, []):
				inner += int(lot.grow(-1).has_point(face.cell))
	print("%d lotes, %d pares em contato, %d divisórias" % [lots.size(), pairs, inner])
	_check(pairs > 1000, "amostra de pares em contato (%d)" % pairs)
	_check(inner > 100, "divisórias internas de pé (%d)" % inner)
	_check(wrong == 0, "peças ao fundo por cima das da frente: %d" % wrong)
	_check(hidden == 0, "móveis encobertos pela parede ao sul: %d" % hidden)
	# Cama encostada na parede leste: a faixa de cima fica na fileira de cima.
	var bands := 0
	for y: int in relief._furniture:
		for piece: Dictionary in relief._furniture[y]:
			bands += int(y < piece.row)
	_check(bands > 50, "móveis de duas fileiras em duas faixas (%d)" % bands)
	# O vão fica livre, entre duas paredes.
	for e: Dictionary in relief.entrances:
		var side := Vector2i(absi(e.normal.y), absi(e.normal.x))
		_check(not relief._face_at.has(e.tile) and relief._face_at.has(e.tile - side) and relief._face_at.has(e.tile + side * e.width), "vão da porta em %s" % e.tile)

func _check_hanging(relief: Node) -> void:
	var seen := 0
	for cell: Vector2i in relief._court_props:
		relief._area = Rect2i(cell - Vector2i(3, 3), Vector2i(7, 7))
		relief._refresh()
		if not relief._walls.has(cell):
			continue
		seen += 1
		for run in _depth.runs(relief._row_items(cell.y)):
			var order: Array = run.items.map(func(i: Dictionary) -> Array: return [i.to, String(i.draw.get_method())])
			var at := order.find([cell.x, "_draw_court"])
			if at >= 0:
				_check(at > 0 and order[at - 1] == [cell.x, "_draw_wall"], "estandarte logo depois da parede em %s" % cell)
				_check(at == order.size() - 1 or order[at + 1][0] > cell.x, "estandarte antes do vizinho a leste em %s" % cell)
	_check(seen >= 20, "estandartes em paredes (%d)" % seen)

## A seleção usa a célula do chão sob o cursor, nunca a arte projetada.
func _check_picking(relief: Node) -> void:
	var grid := root.get_node("Grid")
	var origin: Vector2i = relief._lots[0].rect.position
	_check(not grid.is_walkable(origin) and grid.is_walkable(origin + Vector2i.UP), "a calçada encosta na parede")
	for cell: Vector2i in relief.objects.get_used_cells().slice(0, 4000):
		if relief.TREES.has(relief._tile(relief.objects, cell)):
			_check(grid.world_to_cell(Vector2(cell * 32) + Vector2(-20, -20)) == cell - Vector2i.ONE, "a copa não rouba o clique")
			break

# ------------------------------------------------------------------ masmorras

func _check_dungeon(id: String) -> void:
	var world := (load("res://scenes/world/world_%s.tscn" % id) as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	var relief := world.get_node("DungeonRelief")
	_check(world.y_sort_enabled and relief.y_sort_enabled and relief.z_index == 0, "%s: objetos e criaturas na mesma ordenação" % id)
	_check(world.get_ground().get_parent().z_index < relief._base.z_index and relief._base.z_index < -1, "%s: piso sob as marcas do chão" % id)
	var standing := 0
	for node in relief.get_children():
		if node is Sprite2D:
			standing += 1
			var line := fposmod(node.position.y, 32.0)
			if absf(line - _depth.FOOT) > 2.0:
				_check(false, "%s: objeto em %s ordena pelo pé" % [id, node.position])
	_check(standing > 0, "%s: tem objetos de pé" % id)
	world.free()
