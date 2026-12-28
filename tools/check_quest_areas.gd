extends "res://tools/check_menu_v8.gd"
## Áreas de caça nos mapas (docs/historico/planos/expansao-mundo-e-cacadas.md, seção 6).
## Roteiro de "Seiva escura": aceite, 1/3, 2/3, 3/3, entrega, salvar e
## recarregar, grupo esgotado e reposição; mais estabilidade do destino, duas
## missões no mesmo grupo, névoa, troca de mapa e custo da consulta.
## Usa o grupo real da missão (data/hunt_sites.json e metadata/hunt_site da
## cena); quantidades e células vêm de lá, então resiste a uma nova geração.
## Se a espécie só tem um grupo no mundo, o teste monta um segundo para
## conferir a troca.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_quest_areas.gd -- --save-path=<tmp>/
## Com janela e `--shots=<pasta>`, grava as capturas.

const QUEST := "court_bastiao_1"
const MOB := "blighted_treant"
const SITE_B := "teste_mata_b"
var _qt: Script
var _wm: Node
var _grid: Node
var _log: Node
## Grupo real da missão e os alvos dele.
var _site_a := ""
var _count_a := 0
var _need := 0
## Células do grupo extra (vazio = o mundo já tem outro grupo da espécie).
var _extra: Array[Vector2i] = []

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_shots)
	_qt = load("res://scenes/ui/quest_target.gd")
	_wm = _g("WorldManager")
	_grid = _g("Grid")
	_log = _g("QuestLog")
	await _new_game("knight")
	_god()
	_check_all_hunts()
	_prepare_sites()
	await _check_story()
	await _check_exhausted()
	await _check_shared_group()
	await _check_maps()
	_check_cost()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_quest_areas: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- util --------------------------------------------------------------------

func _god() -> void:
	_player().get_node("Stats").invulnerable = true

func _mini() -> Node:
	return _main.get_node("HUD").minimap

func _map() -> Node:
	return _menu().get_provider("map")

func _jump(cell: Vector2i) -> void:
	_player().global_position = _grid.cell_to_world(_grid.nearest_free(cell, _player(), 8))
	_player().grid_sync()

func _npc(id: String) -> Node2D:
	for n: Node2D in get_nodes_in_group("npc"):
		if n.npc_id == id:
			return n
	return null

## Marcador da missão nos dois mapas, conferindo que são o mesmo destino.
## `polled`: a mudança não tem sinal (prazo, metadados do teste), então vale a
## atualização periódica do minimapa em vez da imediata.
func _marker(id: String, what: String, polled := false) -> Dictionary:
	if polled:
		_mini()._refresh_t = 0.0
	await _wait(3)
	var a: Variant = _mini().marker_for(id)
	_map()._refresh_markers()
	var b: Variant = null
	for m in _map()._markers:
		if m["quest_id"] == id:
			b = m
	if a == null or b == null:
		_check(a == null and b == null, what + ": presente só em um dos mapas")
		return {}
	_check(a["pos"] == b["pos"] and a["kind"] == b["kind"] and a.get("radius") == b.get("radius") and a["label"] == b["label"], what + ": mesmo destino nos dois mapas")
	return a

func _sites_of(site: String) -> Array:
	for g: Dictionary in _qt.groups_of(self, MOB):
		if g["id"] == site:
			return g["spawners"]
	return []

func _others() -> Array:
	return _qt.groups_of(self, MOB).filter(func(g: Dictionary) -> bool: return g["id"] != _site_a)

func _prepare_sites() -> void:
	_need = _log.get_total(QUEST)
	for g: Dictionary in _qt.groups_of(self, MOB):
		if QUEST in g["quests"]:
			_site_a = g["id"]
			_count_a = g["spawners"].size()
	_check(not _site_a.is_empty() and _count_a >= _need, "grupo real de %s: %s com %d" % [QUEST, _site_a, _count_a])
	if _others().is_empty():
		var c: Vector2i = _grid.world_to_cell(_sites_of(_site_a)[0].global_position)
		for d: Vector2i in [Vector2i(90, 40), Vector2i(98, 37), Vector2i(94, 46)]:
			_extra.append(_grid.nearest_free(c + d, null, 8))
	_mark_sites()
	print("grupo %s: %d alvos, meta %d; outros grupos da espécie: %d" % [_site_a, _count_a, _need, _others().size()])

## Recoloca o grupo extra (o mapa é recriado ao carregar).
func _mark_sites() -> void:
	for sp in get_nodes_in_group("enemy_spawner"):
		if sp.get_meta("hunt_site", "") == SITE_B:
			return
	for c: Vector2i in _extra:
		var sp: Node2D = load("res://scripts/world/enemy_spawner.gd").new()
		sp.mob_id = MOB
		sp.set_meta("hunt_site", SITE_B)
		sp.position = _grid.cell_to_world(c)
		_wm.get_current_map().add_child(sp)

func _kill(sp: Node2D) -> void:
	_jump(_grid.world_to_cell(sp.global_position) + Vector2i(4, 0))
	sp.update_activity()
	await _wait(3)
	var mob: Node = sp.get_current()
	if mob == null:
		_check(false, "alvo não surgiu em %s" % sp.global_position)
		return
	mob.get_node("Stats").take_damage(9999999, _player())
	await _wait(2)

## Deixa o ponto esperando `left` segundos, como após um abate.
func _exhaust(sp: Node, left: float) -> void:
	_wm.schedule_respawn(sp.respawn_key(), left)
	if sp.get_current() != null:
		sp._recall(sp.get_current())
	sp._respawning = true
	sp._pending = false
	sp._timer.start(left)

func _reload_save(what: String) -> void:
	_check(_g("SaveSystem").save_game() and _g("SaveSystem").load_game(), "salvar e recarregar: " + what)
	await _wait(5)
	_unpause()
	_god()
	_mark_sites()
	await _wait(2)

# --- agrupamento do mundo como está -------------------------------------------

func _check_all_hunts() -> void:
	var from := _player().global_position
	var has_sites := FileAccess.file_exists("res://data/hunt_sites.json")
	var hunts := 0
	for id: String in _g("QuestDB")._quests if "_quests" in _g("QuestDB") else JSON.parse_string(FileAccess.get_file_as_string("res://data/quests.json")):
		var q: Dictionary = _g("QuestDB").get_quest(id)
		if q.get("objective", {}).get("type", "") != "kill" or q.has("marker_map"):
			continue
		hunts += 1
		_log._state[id] = {"status": 1, "progress": 0}
		var t: Dictionary = _qt.find_target(self, id, from)
		_check(t.get("kind") == "spawner" and t.has("radius") and t["available"] > 0, "área de " + id)
		var linked := false
		var points := 0
		for g: Dictionary in _qt.groups_of(self, q["objective"]["target"]):
			linked = linked or id in g["quests"]
			points += g["spawners"].size()
			_check(g["radius"] >= _qt.AREA_MIN and g["radius"] <= 45.0, "raio de %s: %.1f" % [g["id"], g["radius"]])
			for sp: Node2D in g["spawners"]:
				_check(sp.global_position.distance_to(g["center"]) <= (g["radius"] - 3.0) * 32.0, "ponto dentro da área %s" % g["id"])
		_check(points == _qt.spawners_of(self, q["objective"]["target"]).size(), "todo ponto em um só grupo: " + id)
		if has_sites:
			var g := _group(t)
			_check(linked and id in g.get("quests", []), "aponta para grupo vinculado: " + id)
			_check(t["total"] >= int(q["objective"]["count"]), "%s: %d alvos para meta %d" % [id, t["total"], q["objective"]["count"]])
			_check(g["spawners"].all(func(sp: Node) -> bool: return sp.mob_id == q["objective"]["target"]), "espécie do grupo: " + id)
		_check_stable(id, q["objective"]["target"])
		_log._state.erase(id)
	_check(hunts >= 20, "caçadas conferidas: %d (hunt_sites.json: %s)" % [hunts, has_sites])

## Vai e vem no meio do caminho entre dois grupos, o pior caso para alternar:
## com e sem o vínculo da missão, o destino assenta e não muda mais.
func _check_stable(id: String, mob: String) -> void:
	var groups: Array = _qt.groups_of(self, mob)
	if groups.size() < 2:
		return
	var mid: Vector2 = (groups[0]["center"] + groups[1]["center"]) / 2.0
	var links := groups.map(func(g: Dictionary) -> Array: return g["quests"])
	for keep in [true, false]:
		if not keep:
			for g: Dictionary in groups:
				g["quests"] = []
		_qt._choice.erase(id)
		var changes := 0
		var last := ""
		for i in 30:
			var step := Vector2(30 if i % 2 == 0 else -30, 0) * 32.0
			var t: Dictionary = _qt.find_target(self, id, mid + step)
			changes += 1 if t["group"] != last else 0
			last = t["group"]
		_check(changes <= 2, "%s: destino mudou %d vezes no vai e vem" % [id, changes - 1])
	for i in groups.size():
		groups[i]["quests"] = links[i]
	_qt._choice.erase(id)

func _group(t: Dictionary) -> Dictionary:
	for g: Dictionary in _qt.groups_of(self, t["node"].mob_id):
		if g["id"] == t["group"]:
			return g
	return {}

# --- roteiro de "Seiva escura" -------------------------------------------------

func _check_story() -> void:
	print("=== Seiva escura")
	var king := _npc("court_bastiao")
	_jump(_grid.world_to_cell(king.global_position) + Vector2i(0, 2))
	var fog_before: int = hash(_g("MapFog").serialize())
	king.interact(_player())
	var panel := _main.get_node("DialoguePanel")
	panel.choices_box.get_child(0).pressed.emit()
	panel._close()
	_unpause()
	_check(_log.get_status_string(QUEST) == "active", "aceite no Salão das Folhas")
	var m := await _marker(QUEST, "0/3")
	_check(m.get("group") == _site_a and m["available"] == _count_a and m["next_respawn"] == 0.0, "0/3: grupo da missão com %d alvos (%s, %s)" % [_count_a, m.get("group"), m.get("available")])
	_check(m["label"].ends_with("0 / 3") and m["notice"] == "", "0/3: nome e progresso (%s)" % m["label"])
	_check(_mini().is_offscreen(m), "0/3: fora do minimapa, com seta")
	var area := [m["pos"], m["radius"]]
	await _wait(20)
	_check(hash(_g("MapFog").serialize()) == fog_before or _g("MapFog").is_revealed("overworld", _grid.world_to_cell(m["pos"])) == false, "a área não abre a névoa")
	_check(not _g("MapFog").is_revealed("overworld", _grid.world_to_cell(m["pos"])), "região da área continua coberta")
	await _shot("minimapa_seta.png")
	await _shot_map("mapa_0de3.png", 1.0)
	# Andar de um lado para o outro não troca o destino.
	var home: Vector2i = _grid.world_to_cell(king.global_position)
	var stable := true
	for i in 40:
		var from: Vector2 = _grid.cell_to_world(home + Vector2i(30 if i % 2 == 0 else -30, i - 20))
		var t: Dictionary = _qt.find_target(self, QUEST, from)
		stable = stable and t["pos"] == area[0] and t["group"] == _site_a
	_check(stable, "destino estável ao andar")
	var points := _sites_of(_site_a)
	for n in _need - 1:
		await _kill(points[n])
		m = await _marker(QUEST, "%d/3" % (n + 1))
		_check(_log.get_progress(QUEST) == n + 1 and m["label"].ends_with("%d / 3" % (n + 1)), "progresso %d/3" % (n + 1))
		_check([m["pos"], m["radius"]] == area and m["available"] == _count_a - n - 1, "%d/3: a mesma área, %d disponíveis" % [n + 1, m["available"]])
		_check(not _mini().is_offscreen(m), "%d/3: área visível no minimapa" % (n + 1))
		if n == 0:
			await _shot("minimapa_1de3.png")
			await _shot_map("mapa_1de3.png", 5.0)
			_mini().set_mode(1)
			await _shot("minimapa_grande_1de3.png")
			var rect := Rect2(Vector2.ZERO, _mini().size)
			var tl: Vector2 = _mini().size / 2.0 - _mini()._view_center_img() * _mini().px_per_tile()
			_check(rect.encloses(Rect2(tl, Vector2(_mini().texture.get_size()) * _mini().px_per_tile())), "minimapa grande mostra o mundo inteiro")
			_mini().set_mode(0)
	await _kill(points[_need - 1])
	m = await _marker(QUEST, "3/3")
	_check(_log.get_status_string(QUEST) == "completable" and m.get("kind") == "npc" and not m.has("radius"), "3/3: a área some")
	_check(m["node"] == king and m["label"] == "Entregar: " + king.npc_name, "3/3: orienta para %s" % king.npc_name)
	await _shot("minimapa_3de3.png")
	await _shot_map("mapa_3de3.png", 3.0)
	await _reload_save("meta cumprida")
	m = await _marker(QUEST, "3/3 recarregado", true)
	_check(m.get("kind") == "npc", "entrega indicada depois de recarregar")
	king = _npc("court_bastiao")
	_jump(_grid.world_to_cell(king.global_position) + Vector2i(0, 2))
	king.interact(_player())
	panel.choices_box.get_child(0).pressed.emit()
	panel._close()
	# A pista do serviço chega como nota atrás da conversa.
	for i in 6:
		await _wait(3)
		if panel.visible:
			panel._close()
	_unpause()
	_check(_log.get_status_string(QUEST) == "completed", "entrega ao rei")
	_check((await _marker(QUEST, "entregue")).is_empty(), "indicação limpa ao concluir")
	await _reload_save("concluída")
	_check(_log.get_status_string(QUEST) == "completed" and (await _marker(QUEST, "recarregado")).is_empty(), "sem área depois de recarregar")

# --- grupo esgotado -------------------------------------------------------------

func _check_exhausted() -> void:
	print("=== grupo esgotado")
	var waiting := _sites_of(_site_a).filter(func(sp: Node) -> bool: return sp.availability().state == "waiting")
	_check(waiting.size() == _need, "os %d abatidos ainda esperam após recarregar (%d)" % [_need, waiting.size()])
	for sp in _sites_of(_site_a):
		_exhaust(sp, 33.0)
	_log._state.erase(QUEST)
	_check(_log.start_quest(QUEST), "aceita de novo")
	var m := await _marker(QUEST, "outro grupo")
	var other: String = m.get("group", "")
	_check(other != _site_a and m["available"] > 0, "grupo esgotado: indica outro com alvos")
	# O primeiro volta enquanto o segundo ainda serve: nada de alternar.
	var a0: Node = _sites_of(_site_a)[0]
	a0._timer.stop()
	m = await _marker(QUEST, "primeiro voltou", true)
	_check(m["group"] == other, "não alterna quando o primeiro grupo volta")
	_exhaust(a0, 33.0)
	for g: Dictionary in _others():
		for sp in g["spawners"]:
			_exhaust(sp, 50.0)
	m = await _marker(QUEST, "tudo esgotado", true)
	_check(m["group"] == other and m["available"] == 0 and m["next_respawn"] > 40.0 and m["notice"].begins_with("Reposição em ~"), "sem alvos: mantém a área com prazo (%s)" % m["notice"])
	await _reload_save("esgotado")
	m = await _marker(QUEST, "esgotado recarregado", true)
	_check(m["group"] == _site_a and m["available"] == 0 and m["next_respawn"] > 0.0 and m["next_respawn"] <= 33.0, "prazo segue depois de recarregar (%s)" % m["notice"])
	_jump(_grid.world_to_cell(m["pos"]))
	await _shot("minimapa_esgotado.png")
	await _shot_map("mapa_esgotado.png", 5.0)
	# O prazo passa em tempo de jogo e os pontos voltam a contar.
	_jump(Vector2i(0, 2))
	Engine.time_scale = 10.0
	var t := 0
	while _qt.find_target(self, QUEST, _player().global_position)["available"] == 0 and t < 3000:
		t += 1
		await process_frame
	Engine.time_scale = 1.0
	m = await _marker(QUEST, "reposto", true)
	_check(m["group"] == _site_a and m["available"] > 0 and m["notice"] == "", "aviso some quando o grupo volta")
	_check(_sites_of(_site_a).all(func(sp: Node) -> bool: return sp.get_current() == null), "contagem inclui pontos distantes prontos, sem criar inimigos")

# --- duas missões no mesmo grupo -------------------------------------------------

func _check_shared_group() -> void:
	print("=== duas missões no mesmo grupo")
	_log._state.clear()
	_log._state["wolf_hunt"] = {"status": 1, "progress": 1}
	_log._state["market_guilda_bastiao_1"] = {"status": 1, "progress": 0}
	_log.markers_changed.emit()
	_g("EventBus").quest_started.emit("wolf_hunt")
	var a := await _marker("wolf_hunt", "lobos 1")
	var b := await _marker("market_guilda_bastiao_1", "lobos 2", true)
	if a["group"] != b["group"]:
		# Vínculos diferentes no mundo gerado: força o mesmo grupo.
		_qt._choice["market_guilda_bastiao_1"] = a["group"]
		for g: Dictionary in _qt.groups_of(self, "wolf"):
			g["quests"] = []
		b = await _marker("market_guilda_bastiao_1", "lobos 2", true)
	_check(a["group"] == b["group"] and a["pos"] == b["pos"] and a["stack"] == 0 and b["stack"] == 1, "mesma área em anéis separados")
	_check(a["color"] != b["color"] and a["focused"] and not b["focused"], "cores próprias e destaque da acompanhada")
	_jump(_grid.world_to_cell(a["pos"]) + Vector2i(int(a["radius"]) + 4, 0))
	await _shot("minimapa_duas_missoes.png")
	await _shot_map("mapa_duas_missoes.png", 5.0)
	_log.track("market_guilda_bastiao_1")
	b = await _marker("market_guilda_bastiao_1", "acompanhada trocada")
	_check(b["focused"] and b["stack"] == 0, "destaque segue a missão acompanhada")

# --- outros mapas -----------------------------------------------------------------

func _check_maps() -> void:
	print("=== troca de mapa")
	_log._state.clear()
	_log._state[QUEST] = {"status": 1, "progress": 0}
	_wm.load_map_now("crypt")
	await _wait(4)
	var m := await _marker(QUEST, "cripta")
	_check(m.get("kind") == "exit" and m["node"].target_map == "overworld", "sem a espécie no mapa: indica a saída")
	_log._state[QUEST] = {"status": 2, "progress": 3}
	_log.markers_changed.emit()
	m = await _marker(QUEST, "cripta, meta cumprida")
	_check(m.get("kind") == "exit" and m["label"].begins_with("Entregar"), "meta cumprida: saída rumo à entrega")
	_log._state = {"last_verse": {"status": 1, "progress": 0}}
	_wm.load_map_now("dg_abismo")
	await _wait(4)
	m = await _marker("last_verse", "chefe")
	_check(m.get("kind") == "spawner" and not m.has("radius"), "chefe único continua com marcador exato")
	_log._state = {QUEST: {"status": 1, "progress": 0}}
	_wm.load_map_now("overworld")
	await _wait(4)
	_god()
	# Item de coleta guardado no banco: o destino é o cofre.
	var inv := _player().get_node("Inventory")
	_log._state["seamstress_thread"] = {"status": 1, "progress": 0}
	inv.bank["spider_silk"] = 4
	m = await _marker("seamstress_thread", "item no cofre", true)
	_check(m.get("kind") == "npc" and m["label"].begins_with("Retirar do cofre: "), "item no banco: %s" % m.get("label"))
	inv.bank.erase("spider_silk")
	_log._state.erase("seamstress_thread")
	_mark_sites()
	m = await _marker(QUEST, "de volta", true)
	_check(m.has("radius") and m["group"] == _site_a, "de volta ao mundo: a área reaparece")

func _check_cost() -> void:
	_qt.prepare_index(self)
	var key: String = _qt._index_key
	var t0 := Time.get_ticks_usec()
	for i in 500:
		_qt.find_target(self, QUEST, Vector2(i * 32, 0))
	var us := (Time.get_ticks_usec() - t0) / 500.0
	_check(_qt._index_key == key and us < 500.0, "consulta sem refazer o índice: %.0f µs" % us)
	t0 = Time.get_ticks_usec()
	_qt.clear_index()
	_qt.prepare_index(self)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	var worst := 0.0
	for mob: String in _qt._by_mob:
		t0 = Time.get_ticks_usec()
		_qt.groups_of(self, mob)
		worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
	# Missão recém-aceita: os grupos soltos saem um por consulta.
	_g("QuestLog").start_quest("market_guilda_altarrubra_1")
	var slow := 0.0
	for id: String in _log.get_active_ids():
		_qt.clear_index()
		_qt._site_info("")
		for i in 120:
			t0 = Time.get_ticks_usec()
			_qt.find_target(self, id, Vector2(0, 0))
			slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0)
	_check(slow < 16.0, "aceitar missão não trava o quadro: pior consulta %.1f ms" % slow)
	print("custo: consulta %.0f µs, índice %.1f ms, agrupamento completo %.1f ms, pior consulta após aceitar %.1f ms" % [us, ms, worst, slow])

func _shot_map(file: String, zoom: float) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	_menu().open_tab("map")
	await _wait(4)
	_map().zoom = zoom
	if zoom > 1.0:
		var m: Dictionary = _map()._markers[0]
		_map().view_center = _map().world_to_img(m["pos"])
	_map()._clamp_center()
	await _shot(file)
	_menu().close()
	await _wait(3)
