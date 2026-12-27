class_name Geography
extends RefCounted
## Conversão entre a geografia antiga do overworld (600 × 450, saves até a
## versão 5) e a atual. Usada só pela migração do save (SaveSystem v6).
##
## `data/geography_v5.json` guarda as âncoras antigas: assentamentos,
## acampamentos, entradas de masmorra e desembarques, cada uma com o centro
## e o retângulo antigos. O centro novo vem de data/world_layout.json pelo
## id (os desembarques, calculados pelo gerador, trazem `new`).
##  - dentro de uma âncora: mantém o deslocamento em relação ao centro (as
##    plantas das cidades não mudaram);
##  - fora: escala proporcional ao tamanho do mapa.

const TABLE := "res://data/geography_v5.json"
const LAYOUT := "res://data/world_layout.json"
const FOG_CELL := 4

static var _anchors: Array = []   # {id, old: Rect2i, shift: Vector2i}
static var _scale := Vector2.ONE
static var _bounds := Rect2i()
static var _arrivals: Array[Vector2i] = []

static func _load() -> void:
	if not _anchors.is_empty():
		return
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	_scale = Vector2(float(table["scale"][0]), float(table["scale"][1]))
	_bounds = Rect2i(_v(layout["origin"]), _v(layout["size"]))
	var now := {}
	for group: Array in [["settlements", ""], ["camps", "camp_"], ["dungeons", "dg_"]]:
		for e: Dictionary in layout[group[0]]:
			now[group[1] + String(e["id"])] = _v(e["cell"])
	for a: Dictionary in table["anchors"]:
		var id := String(a["id"])
		var old := _v(a["old"])
		var center: Vector2i = now.get(id, _v(a.get("new", a["old"])))
		var r: Array = a["rect"]
		_anchors.append({"id": id, "old": Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])), "shift": center - old})
	# Menor primeiro: um local pequeno dentro da área de outro prevalece.
	_anchors.sort_custom(func(a, b): return (a["old"] as Rect2i).get_area() < (b["old"] as Rect2i).get_area())
	for c: Array in table.get("arrivals", []):
		_arrivals.append(_v(c))

static func _v(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

## Id da âncora que contém a célula antiga ("" = campo aberto).
static func anchor_of(old_cell: Vector2i) -> String:
	_load()
	for a: Dictionary in _anchors:
		if (a["old"] as Rect2i).has_point(old_cell):
			return a["id"]
	return ""

static func to_new(old_cell: Vector2i) -> Vector2i:
	_load()
	for a: Dictionary in _anchors:
		if (a["old"] as Rect2i).has_point(old_cell):
			return old_cell + (a["shift"] as Vector2i)
	var c := Vector2i((Vector2(old_cell) * _scale).round())
	return c.clamp(_bounds.position, _bounds.end - Vector2i.ONE)

static func to_old(new_cell: Vector2i) -> Vector2i:
	_load()
	for a: Dictionary in _anchors:
		var c := new_cell - (a["shift"] as Vector2i)
		if (a["old"] as Rect2i).has_point(c):
			return c
	return Vector2i((Vector2(new_cell) / _scale).round())

## Converte o bloco `map_fog` do save: cada quadradinho novo pergunta se a
## célula antiga correspondente tinha sido vista. Centros e chegadas de
## viagem são conferidos um a um, para nenhum destino abrir ou fechar.
static func migrate_fog(fog: Dictionary) -> Dictionary:
	_load()
	var e: Dictionary = fog.get("maps", {}).get("overworld", {})
	if e.is_empty() or int(fog.get("cell", FOG_CELL)) != FOG_CELL:
		return fog
	var o := _v(e.get("origin", [0, 0]))
	var s := _v(e.get("size", [0, 0]))
	var n := int(e.get("len", 0))
	var raw := Marshalls.base64_to_raw(String(e.get("data", "")))
	var bits := raw.decompress(n, FileAccess.COMPRESSION_DEFLATE) if n > 0 and not raw.is_empty() else PackedByteArray()
	if n != s.x * s.y or bits.size() != n:
		return fog
	var seen := func(old_cell: Vector2i) -> bool:
		var f := _fog(old_cell) - o
		return f.x >= 0 and f.y >= 0 and f.x < s.x and f.y < s.y and bits[f.y * s.x + f.x] != 0
	var o2 := _fog(_bounds.position)
	var s2 := _fog(_bounds.end - Vector2i.ONE) - o2 + Vector2i.ONE
	var out := PackedByteArray()
	out.resize(s2.x * s2.y)
	for y in s2.y:
		for x in s2.x:
			var center := (Vector2i(x, y) + o2) * FOG_CELL + Vector2i(2, 2)
			if seen.call(to_old(center)):
				out[y * s2.x + x] = 1
	var exact: Array[Vector2i] = _arrivals.duplicate()
	for a: Dictionary in _anchors:
		if not (String(a["id"]).begins_with("camp_") or String(a["id"]).begins_with("dg_") or String(a["id"]).begins_with("land_")):
			var r: Rect2i = a["old"]
			exact.append(_old_center(String(a["id"]), r))
	for c in exact:
		var f := _fog(to_new(c)) - o2
		out[f.y * s2.x + f.x] = 1 if seen.call(c) else 0
	var res := fog.duplicate(true)
	res["maps"]["overworld"] = {"origin": [o2.x, o2.y], "size": [s2.x, s2.y], "len": out.size(),
		"data": Marshalls.raw_to_base64(out.compress(FileAccess.COMPRESSION_DEFLATE))}
	return res

static var _centers: Dictionary = {}

static func _old_center(id: String, fallback: Rect2i) -> Vector2i:
	if _centers.is_empty():
		var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		for a: Dictionary in table["anchors"]:
			_centers[String(a["id"])] = _v(a["old"])
	return _centers.get(id, fallback.get_center())

static func _fog(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / FOG_CELL), floori(float(cell.y) / FOG_CELL))

## Célula segura para quem foi reposicionado: a mais próxima com saída para
## o resto do mundo; se não houver, o assentamento mais próximo.
## Devolve {cell, settlement: "" ou nome}. Precisa do overworld carregado.
static func safe_cell(cell: Vector2i, who: Node) -> Dictionary:
	for r in range(0, 13):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := cell + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == r and Grid.can_enter(c, who) and is_connected_area(c):
					return {"cell": c, "settlement": ""}
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var best := {}
	var best_d := INF
	for s: Dictionary in layout["settlements"]:
		if String(s["type"]) != "ruin" and Vector2(_v(s["cell"]) - cell).length() < best_d:
			best_d = Vector2(_v(s["cell"]) - cell).length()
			best = s
	return {"cell": Grid.nearest_free(_v(best["cell"]), who, 16), "settlement": String(best["name"])}

## A célula alcança pelo menos `need` outras? (não é um bolsão fechado)
static func is_connected_area(from: Vector2i, need: int = 1500) -> bool:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size() and queue.size() < need:
		var c := queue[head]
		head += 1
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not seen.has(c + d) and Grid.is_walkable(c + d):
				seen[c + d] = true
				queue.append(c + d)
	return queue.size() >= need
