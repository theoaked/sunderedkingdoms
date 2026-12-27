extends "res://tools/check_menu_v8.gd"
## Grupos de caça (plano de expansão, seção 4):
##  - toda missão de abate no mundo aberto tem grupo com população
##    suficiente (comum = pedido + 1, elite = pedido); data/hunt_sites.json,
##    o layout e metadata/hunt_site dos pontos contam a mesma coisa;
##  - pontos caminháveis, ligados por caminho local, separados, na faixa da
##    região prevista e fora de zonas seguras, estradas, baús, entradas e
##    chegadas de viagem;
##  - cada missão se completa numa visita: os mobs nascem e os abates contam;
##  - nenhum lobo ou aranha chega ao portão norte do Bastião, nem puxado;
##  - clareiras fixas do layout abertas e sem encontros.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_hunt_sites.gd -- --save-path=<tmp>/

const GATE := Vector2i(0, -23)
var _grid: Node
var _sites: Dictionary
var _layout: Dictionary
var _by_site := {}

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	_grid = _g("Grid")
	_layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	_sites = JSON.parse_string(FileAccess.get_file_as_string("res://data/hunt_sites.json"))["sites"]
	await _new_game("knight")
	_player().get_node("Stats").invulnerable = true
	for sp: Node2D in get_nodes_in_group("enemy_spawner"):
		if sp.has_meta("hunt_site"):
			var id := String(sp.get_meta("hunt_site"))
			if not _by_site.has(id):
				_by_site[id] = []
			_by_site[id].append(sp)
	_check_coverage()
	_check_places()
	_check_clearings()
	await _check_visits()
	await _check_gate()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_hunt_sites: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _v(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

func _home(sp: Node2D) -> Vector2i:
	return _grid.world_to_cell(sp.global_position)

func _elite(mob: String) -> bool:
	return String(_g("MobDB").get_mob(mob).get("rank", "normal")) == "elite"

func _check_coverage() -> void:
	var quests: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests.json"))
	var site_of := {}
	for id: String in _sites:
		for q: String in _sites[id]["quests"]:
			_check(not site_of.has(q), "missão %s em um só grupo" % q)
			site_of[q] = id
	var outside := 0
	for q: String in quests:
		var o: Dictionary = quests[q].get("objective", {})
		if String(o.get("type", "")) != "kill" or quests[q].has("marker_map"):
			continue
		outside += 1
		_check(site_of.has(q), "missão %s sem grupo de caça" % q)
		if not site_of.has(q):
			continue
		var s: Dictionary = _sites[site_of[q]]
		var want := int(o["count"]) + (0 if _elite(o["target"]) else 1)
		_check(s["mob_id"] == o["target"] and int(s["count"]) >= want, "%s: %d de %d %s em %s" % [q, s["count"], want, o["target"], site_of[q]])
	_check(outside == 25, "25 missões de abate no mundo aberto (%d)" % outside)
	_check(_sites.size() == _layout["hunt_sites"].size() and _by_site.size() == _sites.size(), "mesmos grupos no layout, no JSON e na cena")
	for id: String in _sites:
		var points := {}
		for p: Array in _sites[id]["points"]:
			points[_v(p)] = true
		var list: Array = _by_site.get(id, [])
		var same := list.size() == points.size() and list.size() == int(_sites[id]["count"])
		for sp: Node2D in list:
			same = same and points.has(_home(sp)) and sp.mob_id == _sites[id]["mob_id"]
		_check(same, "%s: pontos da cena iguais aos do JSON" % id)
	print("cobertura: %d missões, %d grupos" % [outside, _sites.size()])

func _check_places() -> void:
	var wr := _g("WorldRegions")
	var ground: TileMapLayer = _main.get_node("World/OverworldTiles/Ground")
	var stops: Array[Vector2i] = []
	for n in get_nodes_in_group("npc"):
		if n.has_meta("arrive_cell"):
			stops.append(n.get_meta("arrive_cell"))
	var doors: Array[Vector2i] = []
	for d: Dictionary in _layout["dungeons"]:
		doors.append(_v(d["cell"]))
	for def: Dictionary in _layout["hunt_sites"]:
		var id := String(def["id"])
		var s: Dictionary = _sites[id]
		var c := _v(s["center"])
		var inner: bool = "ruin" in def["bands"] or "tribe" in def["bands"]
		var gap := 14 if _elite(s["mob_id"]) else (4 if inner else 6)
		var ok_regions := []
		for band: String in def["bands"]:
			ok_regions.append({"tribe": "ow_camp_", "ruin": "ow_ruin_", "pass": "ow_pass_", "town": "town_"}.get(band, "ow_%s_%s" % [def["biome"], band]))
		# Trechos mansos (`calm`) trocam a região da faixa por uma própria.
		for calm: Dictionary in _layout.get("calm", []):
			if calm["biome"] == def["biome"]:
				ok_regions.append(String(calm["id"]))
		var cells: Array[Vector2i] = []
		for p: Array in s["points"]:
			cells.append(_v(p))
		var linked := _flood(cells[0], c, int(s["radius"]) + 6)
		for i in cells.size():
			var g := cells[i]
			_check(Vector2(g - c).length() <= float(s["radius"]), "%s: %s dentro do raio" % [id, g])
			_check(linked.has(g), "%s: %s ligado ao grupo por caminho local" % [id, g])
			for j in range(i + 1, cells.size()):
				_check(_grid.cell_distance(g, cells[j]) >= gap, "%s: %s e %s a %d células" % [id, g, cells[j], gap])
			var r: Dictionary = wr.region_at("overworld", g)
			var rid := String(r.get("id", ""))
			_check(not wr.is_safe(r) and ok_regions.any(func(x: String) -> bool: return rid.begins_with(x)), "%s: %s em %s" % [id, g, rid])
			var near_road := false
			for y in range(-1, 2):
				for x in range(-1, 2):
					var data := ground.get_cell_tile_data(g + Vector2i(x, y))
					near_road = near_road or (data != null and String(data.get_custom_data("name")).begins_with("road_cobble"))
			_check(not near_road or inner, "%s: %s fora da estrada" % [id, g])
			for ch: Node2D in get_nodes_in_group("chest"):
				_check(_grid.cell_distance(g, _home(ch)) >= 2, "%s: %s longe do baú %s" % [id, g, ch.name])
			for d in doors:
				_check(_grid.cell_distance(g, d) > 5, "%s: %s longe da entrada %s" % [id, g, d])
			for a in stops:
				_check(_grid.cell_distance(g, a) >= 12, "%s: %s longe da chegada %s" % [id, g, a])

func _flood(from: Vector2i, center: Vector2i, box: int) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var g: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := g + d
			if not seen.has(n) and _grid.cell_distance(n, center) <= box and _grid.is_walkable(n):
				seen[n] = true
				queue.append(n)
	return seen

func _check_clearings() -> void:
	var props: TileMapLayer = _main.get_node("World/OverworldTiles/Objects")
	for cl: Dictionary in _layout["clearings"]:
		var c := _v(cl["cell"])
		var half := _v(cl["half"])
		var r := Rect2i(c - half, half * 2 + Vector2i.ONE)
		var closed := 0
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var g := Vector2i(x, y)
				if not _grid.is_walkable(g) or props.get_cell_source_id(g) >= 0:
					closed += 1
		_check(closed == 0, "clareira %s aberta (%d células ocupadas)" % [c, closed])
		for sp: Node2D in get_nodes_in_group("enemy_spawner"):
			_check(not r.grow(4).has_point(_home(sp)), "clareira %s sem %s" % [c, sp.name])

func _jump(cell: Vector2i) -> void:
	_player().global_position = _grid.cell_to_world(_grid.nearest_free(cell, _player(), 8))
	_player().grid_sync()

## Uma visita por grupo: todos nascem e a missão fecha com o que há ali.
func _check_visits() -> void:
	var log := _g("QuestLog")
	for id: String in _sites:
		_jump(_v(_sites[id]["center"]))
		for sp: Node2D in _by_site[id]:
			sp.update_activity()
		await _wait(3)
		var alive: Array = []
		for sp: Node2D in _by_site[id]:
			var mob: Node = sp.get_current()
			if mob != null:
				mob.set_physics_process(false)
				alive.append(mob)
		_check(alive.size() == int(_sites[id]["count"]), "%s: %d vivos de %d" % [id, alive.size(), _sites[id]["count"]])
		var quests := {}
		for q: String in _sites[id]["quests"]:
			# Missão por etapas: vai direto para a etapa da caça.
			var steps: Array = _g("QuestDB").steps(q)
			var at := maxi(0, steps.find_custom(func(st: Dictionary) -> bool: return st.get("type") == "kill"))
			quests[q] = {"status": 1, "progress": 0, "step": at}
		log.deserialize({"quests": quests})
		var before := {}
		for q: String in quests:
			before[q] = log.step_index(q)
		for mob: Node in alive:
			mob.get_node("Stats").take_damage(9999999, _player())
		await _wait(2)
		for q: String in _sites[id]["quests"]:
			_check((log.get_progress(q) >= log.get_total(q) and log.get_total(q) > 0) or log.step_index(q) > before[q], "%s fecha em %s (%d/%d)" % [q, id, log.get_progress(q), log.get_total(q)])
		_unpause()
	log.deserialize({})

## Nenhum lobo ou aranha alcança o portão norte, mesmo puxado pelo jogador.
func _check_gate() -> void:
	var nearest: Node2D
	for sp: Node2D in get_nodes_in_group("enemy_spawner"):
		if not sp.mob_id in ["wolf", "spider"]:
			continue
		var reach: float = sp.leash_range * sp.LEASH_MULT / 32.0
		var d := Vector2(_home(sp) - GATE).length()
		_check(d > reach, "%s a %.1f células do portão (alcance %.1f)" % [sp.name, d, reach])
		if sp.mob_id == "wolf" and _grid.world_to_cell(sp.global_position).y < GATE.y and not _g("WorldManager").respawn_left(sp.respawn_key()) > 0.0:
			if nearest == null or d < Vector2(_home(nearest) - GATE).length():
				nearest = sp
	_check(nearest != null, "lobo ao norte para o teste")
	if nearest == null:
		return
	_jump(_home(nearest) + Vector2i(0, 4))
	nearest.update_activity()
	await _wait(4)
	var wolf: Node2D = nearest.get_current()
	_check(wolf != null, "lobo %s acordou" % nearest.name)
	if wolf == null:
		return
	wolf.set_physics_process(true)
	for i in 90:
		await physics_frame
	_check(wolf._engaged, "lobo persegue de perto")
	# Recua até o portão, um passo de cada vez, com o lobo atrás.
	var path: Array = _grid.find_path(_grid.cell_of(_player()), GATE, _player(), true)
	_check(not path.is_empty() and path[-1] == GATE, "caminho do bosque ao portão")
	var closest := 999.0
	for cell: Vector2i in path:
		_player().global_position = _grid.cell_to_world(cell)
		_player().grid_sync()
		for i in 14:
			await physics_frame
			if is_instance_valid(wolf):
				closest = minf(closest, Vector2(_grid.cell_of(wolf) - GATE).length())
	for i in 240:
		await physics_frame
		if is_instance_valid(wolf):
			closest = minf(closest, Vector2(_grid.cell_of(wolf) - GATE).length())
	_check(closest > 1.5, "lobo puxado parou a %.1f células do portão" % closest)
	print("portão norte: lobo %s parou a %.1f células" % [nearest.name, closest])
