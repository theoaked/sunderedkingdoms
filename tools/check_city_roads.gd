extends SceneTree
## Portões, estradas e salas de chefe.
##  - cada cidade murada tem pelo menos 9 saídas, em todos os lados;
##  - de todo portão se chega, só pisando em estrada, ao anel, às outras
##    cidades e vilas, à Cripta, à Caverna e às masmorras fora da cratera;
##  - nas masmorras a câmera não prende na borda, e na sala do chefe a sala
##    fica fora das colunas laterais do HUD.
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_city_roads.gd -- --save-path=<tmp>/ [--shots=<pasta>]

const ROAD := ["dirt", "road_dirt", "road_cobble", "sandstone_floor", "snow_path", "paving", "dock_wood",
	"limestone", "cracked_earth", "ice"]
const TILES := "res://scenes/world/overworld_tiles.tscn"
## Contorno relativo ao centro: cidade com mercado e bairro do sul, e corte.
const CITY := [Rect2i(-18, -26, 37, 56), Rect2i(-34, -19, 16, 28)]
const BASTIAO := [Rect2i(-20, -23, 40, 49), Rect2i(-36, -19, 16, 28)]

var _ok := 0
var _fails := 0
var _started := false
var _ground: TileMapLayer
var _objects: TileMapLayer
var _shots := ""

func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run.call_deferred()
	return false

func _check(cond: bool, msg: String) -> void:
	if cond:
		_ok += 1
	else:
		_fails += 1
		printerr("FALHOU: ", msg)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	if root.get_node("SaveSystem").is_default_path():
		printerr("use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(1)
		return
	_check_roads()
	await _check_boss_rooms()
	print("check_city_roads: %d ok, %d falha(s)" % [_ok, _fails])
	quit(1 if _fails > 0 else 0)

func _solid(layer: TileMapLayer, g: Vector2i) -> bool:
	var data := layer.get_cell_tile_data(g)
	return data != null and data.get_collision_polygons_count(0) > 0

func _open(g: Vector2i) -> bool:
	return _ground.get_cell_source_id(g) >= 0 and not _solid(_ground, g) and not _solid(_objects, g)

func _is_road(g: Vector2i) -> bool:
	if not _open(g):
		return false
	return String(_ground.get_cell_tile_data(g).get_custom_data("name")).trim_suffix("_0").trim_suffix("_1") in ROAD

func _check_roads() -> void:
	var tiles: Node = (load(TILES) as PackedScene).instantiate()
	_ground = tiles.get_node("Ground")
	_objects = tiles.get_node("Objects")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	# Rede de estradas a partir da praça do Bastião.
	var start := Vector2i(-1, -1)
	var net := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var g := queue[head]
		head += 1
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not net.has(g + d) and _is_road(g + d):
				net[g + d] = true
				queue.append(g + d)
	print("rede de estradas: %d células" % net.size())
	for s: Dictionary in layout.settlements:
		var c := Vector2i(int(s.cell[0]), int(s.cell[1]))
		if s.type == "ruin":
			continue
		var hit := false
		for y in range(-2, 3):
			for x in range(-2, 3):
				hit = hit or net.has(c + Vector2i(x, y))
		_check(hit, "%s ligada à rede de estradas" % s.name)
		if s.type in ["city", "port"]:
			_check_gates(s, c, net)
	for spot: Array in [["Cripta", Vector2i(-30, -23)], ["Caverna", Vector2i(40, -31)]]:
		_check(_touches(spot[1], net), "%s ligada à rede de estradas" % spot[0])
	for d: Dictionary in layout.dungeons:
		if d.biome != "cataclysm":
			_check(_touches(Vector2i(int(d.cell[0]), int(d.cell[1])), net), "%s ligada à rede de estradas" % d.name)
	tiles.free()

func _touches(c: Vector2i, net: Dictionary) -> bool:
	for y in range(-2, 3):
		for x in range(-2, 3):
			if net.has(c + Vector2i(x, y)):
				return true
	return false

func _check_gates(s: Dictionary, c: Vector2i, net: Dictionary) -> void:
	var rects: Array = (BASTIAO if s.id == "bastiao" else CITY).map(
		func(r: Rect2i) -> Rect2i: return Rect2i(r.position + c, r.size))
	var sides := {}
	var total := 0
	for r: Rect2i in rects:
		for e: Array in [[r.position, Vector2i.RIGHT, r.size.x, Vector2i.UP],
				[Vector2i(r.position.x, r.end.y - 1), Vector2i.RIGHT, r.size.x, Vector2i.DOWN],
				[r.position, Vector2i.DOWN, r.size.y, Vector2i.LEFT],
				[Vector2i(r.end.x - 1, r.position.y), Vector2i.DOWN, r.size.y, Vector2i.RIGHT]]:
			var width := 0
			for k in int(e[2]) + 1:
				var g: Vector2i = e[0] + e[1] * k
				var out: Vector2i = g + e[3]
				var inside := rects.any(func(q: Rect2i) -> bool: return q.has_point(out))
				if k < int(e[2]) and not inside and _open(g):
					width += 1
					_check(net.has(g) and net.has(out) and net.has(out + e[3]), "%s: portão em %s sai na estrada" % [s.name, g - c])
				elif width > 0:
					_check(width >= 2 and width <= 3, "%s: portão com %d células" % [s.name, width])
					total += 1
					sides[e[3]] = int(sides.get(e[3], 0)) + 1
					width = 0
	print("  %s: %d saídas (N %d, S %d, O %d, L %d)" % [s.name, total, sides.get(Vector2i.UP, 0),
		sides.get(Vector2i.DOWN, 0), sides.get(Vector2i.LEFT, 0), sides.get(Vector2i.RIGHT, 0)])
	_check(total >= 9, "%s: só %d saídas" % [s.name, total])
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		_check(int(sides.get(d, 0)) >= 2, "%s: duas saídas para %s" % [s.name, d])

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _check_boss_rooms() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(6)
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	var world := root.get_node("WorldManager")
	var regions := root.get_node("WorldRegions")
	var screen := Vector2(1280, 720)
	var framing: GDScript = load("res://scripts/world/boss_camera.gd")
	for map_id: String in world.MAPS:
		if map_id == "overworld":
			continue
		var region: Dictionary = regions.get_region(map_id + "_boss")
		_check(not region.is_empty(), map_id + " tem sala de chefe")
		if region.is_empty():
			continue
		world.load_map_now(map_id)
		await _frames(3)
		paused = false
		var player: Node2D = current_scene.get_node("Player")
		player.set_physics_process(false)
		for e in get_nodes_in_group("enemy"):
			e.set_physics_process(false)
		var cam: Camera2D = player.get_node("Camera2D")
		var r: Array = region.rects[0]
		var room := Rect2(r[0] * 32, r[1] * 32, r[2] * 32, r[3] * 32)
		for corner: Vector2 in [Vector2(2, 2), Vector2(r[2] - 2, r[3] - 2), Vector2(r[2] - 2, 2), Vector2(2, r[3] - 2)]:
			player.global_position = room.position + corner * 32
			await create_timer(0.06).timeout
			while cam.position.distance_to(framing.focus_point(room, player.global_position, screen, cam.zoom) - player.global_position) > 0.5:
				await process_frame
			await _frames(2)
			var at := (player.global_position - cam.get_screen_center_position()) * cam.zoom + screen / 2
			_check(at.x > 210 and at.x < screen.x - 210 and at.y > 40 and at.y < screen.y - 40,
				"%s: player fora do HUD no canto %s (%s)" % [map_id, corner, at])
			if r[2] <= 14:
				var left := (room.position.x + 32 - cam.get_screen_center_position().x) * cam.zoom.x + screen.x / 2
				var right := (room.end.x - 32 - cam.get_screen_center_position().x) * cam.zoom.x + screen.x / 2
				_check(left >= 210 and right <= screen.x - 210, "%s: chão da sala entre as colunas do HUD (%d a %d)" % [map_id, left, right])
		if _shots != "" and map_id in ["dg_catacumbas", "dg_tumba", "dg_mina", "crypt"]:
			player.global_position = room.get_center() + Vector2(-64, 64)
			await create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(_shots.path_join("chefe_%s.png" % map_id))
	# Saiu da sala: a câmera volta ao player.
	var p: Node2D = current_scene.get_node("Player")
	world.load_map_now("overworld")
	await _frames(3)
	if _shots != "":
		for e: Array in [["ponte_altarrubra", Vector2i(336, -38)], ["anel_altarrubra", Vector2i(338, -34)], ["cripta", Vector2i(-29, -21)],
				["portao_porto", Vector2i(643, 72)], ["portao_fortefrio", Vector2i(131, -217)], ["portao_solmorto", Vector2i(149, 231)]]:
			p.global_position = Vector2(e[1] * 32) + Vector2(16, 16)
			await create_timer(1.2).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(_shots.path_join("%s.png" % e[0]))
	_check((p.get_node("Camera2D") as Camera2D).position == Vector2.ZERO, "câmera volta ao player fora da masmorra")
