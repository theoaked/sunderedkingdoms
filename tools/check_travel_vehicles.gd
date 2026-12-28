extends "res://tools/check_menu_v8.gd"
## Veículos das paradas de viagem (plano de expansão, §7):
##  - as 8 paradas têm veículo com arte própria, sem sobreposição;
##  - carroça em chão livre fora da rua; casco inteiro na água, encostado
##    numa margem alcançável; barqueiro e chegada em terra;
##  - chegada livre e alcançável; NPC acessível; rondas, portas, saídas,
##    portões e pontos de surgimento sem obstrução;
##  - só a base bloqueia; quem está ao norte desenha atrás e ao sul na frente;
##  - teclado e controle abrem o diálogo na chegada; o clique escolhe o NPC;
##  - viajar de verdade chega à parada; voltar de outro mapa refaz a cena;
##  - tarifas: tabela do mapa antigo (baseline.json) contra a atual.
## Com janela e `-- --shots=<pasta>` salva as 8 paradas em 1280 × 720.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_travel_vehicles.gd -- --save-path=<tmp>/

const BASELINE := "res://evidencias/expansao_mundo/passo_1/baseline.json"
const STOPS := ["cart/bastiao", "cart/altarrubra", "cart/porto_bruma", "cart/solmorto", "cart/fortefrio",
	"boat/porto_bruma", "boat/enseada", "boat/cabo_gelado"]
## Carroças dos vilarejos, com a arte do bioma.
const VILLAGES := 17
var _grid: Node
var _wm: Node
var _travel: Script

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_travel_vehicles: use -- --save-path=<pasta temporária>/")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_grid = _g("Grid")
	_wm = _g("WorldManager")
	_travel = load("res://scripts/world/travel.gd")
	await _new_game("knight")
	_player().get_node("Stats").invulnerable = true
	_check_vehicles()
	_check_people()
	_check_fares()
	await _check_depth()
	await _check_trip()
	await _check_talk()
	var before := _bases()
	_wm.load_map_now("crypt")
	await _wait(3)
	_wm.load_map_now("overworld")
	await _wait(3)
	_check(_bases() == before, "mesmas vagas depois de trocar de mapa")
	for key: String in STOPS:
		_check(not _grid.is_walkable(_fleet().vehicles[key]["base"].position), "%s bloqueia depois de trocar de mapa" % key)
	if not _shots.is_empty():
		await _take_shots()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_travel_vehicles: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _fleet() -> Node:
	return get_first_node_in_group("travel_vehicles")

func _bases() -> Dictionary:
	var out := {}
	for key: String in _fleet().vehicles:
		out[key] = _fleet().vehicles[key]["base"]
	return out

func _cells(base: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(base.position.y, base.end.y):
		for x in range(base.position.x, base.end.x):
			out.append(Vector2i(x, y))
	return out

func _jump(cell: Vector2i) -> void:
	_player().global_position = _grid.cell_to_world(cell)
	_player().grid_sync()
	_player().get_node("Camera2D").reset_smoothing()

## Células alcançadas a pé a partir da praça, só com passos ortogonais.
func _flood() -> Dictionary:
	var rect: Rect2i = _grid.get_rect()
	var w := rect.size.x
	var walk: PackedByteArray = _grid._walk
	var seen := PackedByteArray()
	seen.resize(walk.size())
	var start := (2 - rect.position.y) * w - rect.position.x
	var queue := PackedInt32Array([start])
	seen[start] = 1
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		for j: int in [i - w, i + w, i - 1 if i % w > 0 else -1, i + 1 if i % w < w - 1 else -1]:
			if j >= 0 and j < seen.size() and seen[j] == 0 and walk[j] == 1:
				seen[j] = 1
				queue.append(j)
	return {"seen": seen, "rect": rect}

func _reached(flood: Dictionary, c: Vector2i) -> bool:
	var r: Rect2i = flood["rect"]
	return r.has_point(c) and flood["seen"][(c.y - r.position.y) * r.size.x + c.x - r.position.x] == 1

func _check_vehicles() -> void:
	var fleet := _fleet()
	_check(fleet != null, "nó dos veículos no mapa")
	var all: Dictionary = fleet.vehicles
	_check(all.size() == STOPS.size() + VILLAGES, "todas as paradas com veículo (%d)" % all.size())
	var flood := _flood()
	var taken := {}
	var sprites := {}
	for key: String in STOPS:
		_check(all.has(key), "%s com veículo" % key)
	for key: String in all:
		var v: Dictionary = all[key]
		var net := key.get_slice("/", 0)
		var npc: Node2D = _travel.stop_npc(self, net, key.get_slice("/", 1))
		var at: Vector2i = _grid.world_to_cell(npc.global_position)
		var arrive: Vector2i = npc.get_meta("arrive_cell")
		var base: Rect2i = v["base"]
		sprites[v["sprite"]] = true
		_check(v["sprite"] == key.replace("/", "_") or not key in STOPS, "%s com arte própria (%s)" % [key, v["sprite"]])
		for c in _cells(base):
			_check(not _grid.is_walkable(c), "%s: base bloqueia %s" % [key, c])
			_check(not taken.has(c), "%s: base sem outra por cima em %s" % [key, c])
			taken[c] = key
			_check(fleet._water(c) == (net == "boat"), "%s: %s em %s" % [key, c, "água" if net == "boat" else "terra"])
			if net == "cart":
				_check(not fleet._street(c), "%s: fora da rua em %s" % [key, c])
		# Só a base bloqueia: em volta, bloqueio só de tile ou de outro corpo.
		var body: StaticBody2D = v["node"]
		var shape := body.get_child(1) as CollisionShape2D
		var rect: Rect2 = shape.global_transform * shape.shape.get_rect()
		_check(rect == Rect2(base.position * 32, base.size * 32), "%s: corpo igual à base" % key)
		_check(_grid.can_enter(arrive) and _reached(flood, arrive), "%s: chegada livre e alcançável" % key)
		_check(not fleet._water(at) and not fleet._water(arrive), "%s: NPC e chegada em terra" % key)
		var near := 0
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			near += int(_reached(flood, at + d))
		_check(near >= 1 and _grid.cell_distance(at, arrive) <= 1, "%s: NPC acessível (%d lados)" % [key, near])
		var art: Rect2 = v["art"]
		for c: Vector2i in [at, arrive]:
			_check(not art.intersects(Rect2(c * 32, Vector2(32, 32))), "%s: arte não cobre %s" % [key, c])
		if net == "cart":
			_check(_grid.cell_distance(at, base.get_center()) <= 9, "%s: na mesma tela do NPC (%s)" % [key, base.get_center() - at])
			var side := false
			for c in _cells(base.grow(1)):
				side = side or _reached(flood, c)
			_check(side, "%s: dá para chegar ao lado" % key)
		else:
			var shore: Vector2i = v["shore"]
			_check(_reached(flood, shore), "%s: margem alcançável" % key)
			_check(base.grow(1).has_point(shore), "%s: casco encostado na margem" % key)
			var path: Array = v["path"]
			for c: Vector2i in path:
				if not _grid.is_walkable(c):
					_check(false, "%s: caminho sinalizado livre em %s" % [key, c])
			_check(v["far"] == v.has("sign"), "%s: placa só quando o cais é longe" % key)
			print("%s: %d passos do barqueiro ao casco, %s" % [key, path.size(), "sinalizado" if v["far"] else "à vista"])
		print("%s: NPC %s, chegada %s, base %s" % [key, at, arrive, base])
	_check(sprites.size() == 8, "oito desenhos diferentes")
	for n in get_nodes_in_group("map_exit"):
		var c: Vector2i = _grid.world_to_cell(n.global_position)
		_check(not taken.has(c), "saída %s livre" % n.name)
	for n in get_nodes_in_group("enemy_spawner"):
		if taken.has(_grid.world_to_cell(n.global_position)):
			_check(false, "ponto de surgimento %s sob veículo" % n.name)
	for c: Vector2i in get_first_node_in_group("overworld_relief").passage_cells():
		if taken.has(c):
			_check(false, "porta %s bloqueada" % c)

func _check_people() -> void:
	var life: Node = _wm.get_current_map().get_node("TownLife")
	var legs := 0
	var cut := 0
	for w in life._people:
		for i in w.stops.size():
			var a: Vector2i = w.stops[i]
			var b: Vector2i = w.stops[(i + 1) % w.stops.size()]
			if a != b:
				legs += 1
				var path: Array = _grid.find_path(a, b, null, true)
				if path.is_empty() or path[-1] != b:
					cut += 1
					printerr("ronda cortada: %s %s -> %s" % [w.actor.npc_id, a, b])
	_check(cut == 0 and legs > 0, "%d trechos de ronda completos" % legs)
	for place: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))["settlements"]:
		if place["type"] == "village":
			continue
		var c := Vector2i(int(place["cell"][0]), int(place["cell"][1]))
		for key: String in STOPS:
			if key.get_slice("/", 1) == place["id"]:
				var arrive: Vector2i = _travel.stop_cell(self, key.get_slice("/", 0), place["id"])
				var path: Array = _grid.find_path(arrive, c + Vector2i(0, 2), null, true)
				_check(not path.is_empty() and path[-1] == c + Vector2i(0, 2), "%s: da chegada à praça" % key)

## Compara as tarifas; a fórmula não muda.
func _check_fares() -> void:
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(BASELINE)))["stops"]
	var sum_old := 0
	var sum_new := 0
	print("tarifa | antes | agora")
	for key: String in STOPS:
		var net := key.get_slice("/", 0)
		var from := key.get_slice("/", 1)
		for to: String in old[key]["fares"]:
			var was := int(old[key]["fares"][to])
			var now: int = _travel.price(self, net, from, to)
			_check(now >= was and now <= was * 2 and now % 5 == 0, "%s → %s: %d → %d" % [key, to, was, now])
			_check(now == _travel.price(self, net, to, from), "%s ↔ %s: mesmo preço" % [key, to])
			if from < to:
				sum_old += was
				sum_new += now
				print("%s ↔ %s | %d | %d (%+d%%)" % [key, to, was, now, roundi(100.0 * (now - was) / was)])
	print("soma das rotas: %d → %d (%+d%%)" % [sum_old, sum_new, roundi(100.0 * (sum_new - sum_old) / sum_old)])

## Norte atrás, sul na frente, pela mesma ordenação do cenário.
func _check_depth() -> void:
	for key: String in STOPS:
		var v: Dictionary = _fleet().vehicles[key]
		var body: Node2D = v["node"]
		var base: Rect2i = v["base"]
		_check(body.get_parent().y_sort_enabled and body.z_index == 0 and body.get_node("Art").z_index == 0, "%s: ordena por Y" % key)
		_check(_grid.cell_to_world(Vector2i(0, base.position.y - 1)).y < body.global_position.y, "%s: quem passa ao norte fica atrás" % key)
		_check(_grid.cell_to_world(Vector2i(0, base.end.y)).y > body.global_position.y, "%s: quem passa ao sul fica na frente" % key)
	# Escondido atrás da lona, o veículo clareia; na frente, volta ao normal.
	var cart: Dictionary = _fleet().vehicles["cart/bastiao"]
	var art: Sprite2D = cart["node"].get_node("Art")
	var spot: Vector2i = cart["base"].position + Vector2i(1, -1)
	_check(_grid.can_enter(spot, _player()), "dá para passar atrás da carroça")
	_jump(spot)
	await create_timer(0.5).timeout
	_check(art.self_modulate.a < 0.5, "a lona clareia com o jogador atrás (%.2f)" % art.self_modulate.a)
	_jump(cart["base"].position + Vector2i(1, 1))
	await create_timer(0.5).timeout
	_check(art.self_modulate.a == 1.0, "a lona volta ao normal com o jogador na frente")

func _check_trip() -> void:
	var fog := _g("MapFog")
	_player().get_node("Inventory").gold = 5000
	for leg: Array in [["cart", "bastiao", "altarrubra"], ["cart", "altarrubra", "porto_bruma"], ["boat", "porto_bruma", "enseada"],
			["boat", "enseada", "cabo_gelado"], ["cart", "porto_bruma", "solmorto"], ["cart", "solmorto", "fortefrio"]]:
		var dest: Vector2i = _travel.stop_cell(self, leg[0], leg[2])
		if not fog.is_revealed("overworld", dest):
			fog.reveal("overworld", dest)
		var err: String = _travel.go(self, leg[0], leg[1], leg[2], true)
		await _wait(2)
		var cell: Vector2i = _grid.cell_of(_player())
		_check(err == "" and _grid.cell_distance(cell, dest) <= 1, "%s %s → %s chega em %s (%s)" % [leg[0], leg[1], leg[2], cell, err])
		var free := 0
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			free += int(_grid.can_step(cell, d, _player()))
		_check(free >= 1, "%s: dá para sair da chegada" % leg[2])

## Da célula de chegada, teclado e controle abrem a viagem; o clique escolhe o NPC.
func _check_talk() -> void:
	var panel: Node = _main.get_node("DialoguePanel")
	for key: String in STOPS:
		var net := key.get_slice("/", 0)
		var npc: Node2D = _travel.stop_npc(self, net, key.get_slice("/", 1))
		_jump(npc.get_meta("arrive_cell"))
		await _wait(3)
		for input: String in ["teclado", "controle"]:
			match input:
				"teclado": await _key(KEY_E)
				"controle": await _pad(JOY_BUTTON_A)
			await _wait(2)
			_check(panel._current_npc == npc, "%s: %s fala com o NPC" % [key, input])
			if panel._current_npc != null:
				panel._close()
			await _wait(2)
		# A posição do cursor vem do sistema, então o clique é conferido pela
		# escolha do alvo, com as mesmas regras de `_try_click_interact`.
		var p := _player()
		_check(p.find_interactable_near(npc.global_position, p.CLICK_PICK_RADIUS) == npc
			and p.global_position.distance_to(npc.global_position) <= p.CLICK_INTERACT_RANGE, "%s: clique alcança o NPC" % key)

func _take_shots() -> void:
	for key: String in STOPS:
		var v: Dictionary = _fleet().vehicles[key]
		var net := key.get_slice("/", 0)
		_jump(_travel.stop_cell(self, net, key.get_slice("/", 1)))
		await _snap(key.replace("/", "_"))
		if v.get("far", false):
			_jump(v["shore"])
			await _snap(key.replace("/", "_") + "_cais")
	# Oclusão: atrás e na frente da mesma carroça.
	var base: Rect2i = _fleet().vehicles["cart/bastiao"]["base"]
	for spot: Array in [["atras", Vector2i(base.position.x + 1, base.position.y - 1)], ["frente", Vector2i(base.position.x + 1, base.end.y)]]:
		_jump(spot[1])
		await _snap("oclusao_" + spot[0])
	# Bancada da oficina de Duna Partida (mesmo relevo).
	for n in get_nodes_in_group("npc"):
		if n.npc_id == "market_couro_duna":
			_jump(_grid.nearest_free(_grid.world_to_cell(n.global_position) + Vector2i(0, 3), _player()))
			await _snap("oficina_duna")

func _snap(file: String) -> void:
	await _wait(170 if file.begins_with("boat") else 40)
	root.get_texture().get_image().save_png(_shots.path_join(file + ".png"))
