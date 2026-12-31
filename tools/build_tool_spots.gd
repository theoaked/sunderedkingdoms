extends "res://tools/check_build.gd"
## Escolhe os lugares das três ferramentas (passo 5.5) medindo os mapas prontos e
## grava data/tool_spots.json. Rodar de novo depois de tools/build_overworld.gd ou
## tools/build_dungeons_v7.gd. O conteúdo dos baús fica em data/chests.json.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/build_tool_spots.gd -- --save-path=<tmp>/

const OUT := "res://data/tool_spots.json"
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
## Atalhos por lanterna: masmorras de mortos-vivos, da mais fácil à mais difícil.
const CRACKED := ["crypt", "dg_catacumbas", "dg_tumba", "dg_cripta_gelo"]
const NICHES := ["crypt", "cave", "dg_catacumbas", "dg_tumba"]
const LAVA := ["dg_coracao", "dg_abismo"]

var water := {}
var lava := {}
var reach := {}

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string("{\"_doc\": []}\n")
	file.close()
	await _new_game("mage")
	P = _player()
	G = _g("Grid")
	var out := {"overworld": _overworld()}
	var world := _g("WorldManager")
	for id: String in world.MAPS:
		if id == "overworld":
			continue
		world.load_map_now(id)
		await _wait(5)
		_read(world.get_current_map())
		_flood(G.cell_of(P))
		var list := []
		if id in CRACKED:
			list.append_array(_shortcut(id))
		if id in NICHES:
			list.append_array(_niche(id, world.get_current_map()))
		if id in LAVA:
			for c: Vector2i in _lava_spots(1, 0):
				list.append({"id": "tool_lava_" + id, "kind": "lava", "at": _a(c)})
		if not list.is_empty():
			out[id] = list
	var lines := []
	for id: String in out:
		lines.append("\t\"%s\": [\n\t\t%s\n\t]" % [id, ",\n\t\t".join(out[id].map(func(i: Dictionary) -> String: return JSON.stringify(i)))])
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("{\n%s\n}\n" % ",\n".join(lines))
	f.close()
	print(FileAccess.get_file_as_string(OUT))
	quit()

static func _a(c: Vector2i) -> Array:
	return [c.x, c.y]

func _read(map: Node) -> void:
	water.clear()
	lava.clear()
	var layer: TileMapLayer = map.get_ground()
	var known := {}
	for c in layer.get_used_cells():
		var key := Vector3i(layer.get_cell_source_id(c), layer.get_cell_atlas_coords(c).x, layer.get_cell_atlas_coords(c).y)
		if not known.has(key):
			var td := layer.get_cell_tile_data(c)
			known[key] = String(td.get_custom_data("name")) if td else ""
		var n: String = known[key]
		if n == "lava":
			lava[G.world_to_cell(layer.to_global(layer.map_to_local(c)))] = true
		elif n.begins_with("deep_water"):
			water[G.world_to_cell(layer.to_global(layer.map_to_local(c)))] = true

## Tudo aonde se chega a pé, com o número de passos.
func _flood(from: Vector2i, most := 1 << 30) -> Dictionary:
	var seen := {from: 0}
	var line: Array[Vector2i] = [from]
	var i := 0
	while i < line.size():
		var c := line[i]
		i += 1
		if seen[c] >= most:
			continue
		for d in DIRS:
			if not seen.has(c + d) and G.is_walkable(c + d):
				seen[c + d] = seen[c] + 1
				line.append(c + d)
	if most == 1 << 30:
		reach = seen
	return seen

func _overworld() -> Array:
	_read(_g("WorldManager").get_current_map())
	_flood(G.cell_of(P))
	print("água %d, lava %d, a pé %d" % [water.size(), lava.size(), reach.size()])
	var out := []
	# Travessias: água de 3 a 6 células entre duas margens longe uma da outra a pé.
	var pairs := []
	for c: Vector2i in water:
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if not reach.has(c - d):
				continue
			var k := 0
			while k < 8 and water.has(c + d * k):
				k += 1
			var b: Vector2i = c + d * k
			if k >= 3 and k <= 7 and reach.has(b):
				pairs.append([c - d, b, reach[c - d]])
	print("pares de margem: ", pairs.size())
	pairs.sort_custom(func(x: Array, y: Array) -> bool: return x[2] < y[2])
	var chosen := []
	for p: Array in pairs:
		if chosen.size() >= 3:
			break
		if chosen.any(func(o: Array) -> bool: return Vector2(o[0]).distance_to(p[0]) < 60.0):
			continue
		if _flood(p[0], 60).has(p[1]):
			continue
		chosen.append(p)
		out.append({"id": "tool_cross_%d" % chosen.size(), "kind": "cross", "a": _a(p[0]), "b": _a(p[1])})
	# Jangadas: água larga em volta, a até 9 células de uma margem reta.
	var rafts := []
	for c: Vector2i in water:
		var far := true
		for y in range(-2, 3):
			for x in range(-2, 3):
				far = far and water.has(c + Vector2i(x, y))
		if not far:
			continue
		for d in DIRS:
			for k in range(4, 10):
				if G.is_walkable(c + d * k):
					if reach.has(c + d * k):
						rafts.append([c, d, k, reach[c + d * k]])
					break
	print("jangadas possíveis: ", rafts.size())
	rafts.sort_custom(func(x: Array, y: Array) -> bool: return x[3] < y[3])
	var put: Array[Vector2i] = []
	for r: Array in rafts:
		if put.size() >= 3:
			break
		if put.any(func(o: Vector2i) -> bool: return Vector2(o).distance_to(r[0]) < 70.0):
			continue
		put.append(r[0])
		out.append({"id": "tool_raft_%d" % put.size(), "kind": "raft", "at": _a(r[0]), "a": _a(r[0] + r[1] * r[2]), "b": _a(r[0] + r[1]), "chest": _a(r[0] - r[1])})
	for c: Vector2i in _lava_spots(3, 24):
		out.append({"id": "tool_lava_ow_%d" % (out.size() - 5), "kind": "lava", "at": _a(c)})
	return out

## Células de lava longe da margem, espalhadas.
func _lava_spots(count: int, apart: int) -> Array:
	var depth := []
	for c: Vector2i in lava:
		var near := 9.0
		for y in range(-3, 4):
			for x in range(-3, 4):
				var o := c + Vector2i(x, y)
				if not lava.has(o):
					near = minf(near, Vector2(x, y).length() if reach.has(o) else 9.0)
		# Alguma margem a pé tem de estar por perto: a bota aguenta poucos segundos.
		if near < 9.0 and near >= 1.9:
			depth.append([c, near])
	depth.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
	var out := []
	for d: Array in depth:
		if out.size() < count and not out.any(func(o: Vector2i) -> bool: return Vector2(o).distance_to(d[0]) < apart):
			out.append(d[0])
	return out

## Na sala do chefe ou colado nela.
func _boss_room(id: String, c: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.ZERO, Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
		if String(_g("WorldRegions").region_at(id, c + d).get("id", "")).ends_with("_boss"):
			return true
	return false

## Parede de até 6 células entre dois lados separados por uma volta grande.
func _shortcut(id: String) -> Array:
	var best := []
	var gain := 24
	for a: Vector2i in reach:
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if G.is_walkable(a + d) or _boss_room(id, a):
				continue
			for k in range(2, 8):
				var b := a + d * k
				if G.is_walkable(b):
					if reach.has(b) and not _boss_room(id, b) and absi(reach[a] - reach[b]) >= gain:
						var walk: int = G.find_path(a, b, null, true).size()
						if walk > gain:
							gain = walk
							best = [a, b]
					break
	print(id, ": atalho poupa ", gain, " passos ", best)
	return [] if best.is_empty() else [{"id": "tool_gap_" + id, "kind": "shortcut", "a": _a(best[0]), "b": _a(best[1])}]

## Fundo de um beco: parede grossa ao norte, longe dos outros baús e do chefe.
func _niche(id: String, map: Node) -> Array:
	var chests := map.find_children("*", "Chest", true, false).map(func(c: Node) -> Vector2i: return G.world_to_cell(c.global_position))
	var best := Vector2i.ZERO
	var score := -1
	for c: Vector2i in reach:
		if G.is_walkable(c + Vector2i.UP) or G.is_walkable(c + Vector2i.UP * 2) or _boss_room(id, c):
			continue
		if chests.any(func(o: Vector2i) -> bool: return Vector2(o).distance_to(c) < 7.0):
			continue
		var s: int = reach[c]
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
			s += 0 if G.is_walkable(c + d) else 6
		if s > score:
			score = s
			best = c
	return [{"id": "tool_niche_" + id, "kind": "niche", "a": _a(best), "b": _a(best + Vector2i.UP)}]
