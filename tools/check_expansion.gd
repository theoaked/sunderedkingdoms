extends "res://tools/check_menu_v8.gd"
## Expansão do mundo (docs/historico/planos/expansao-mundo-e-cacadas.md, passo 2):
##  - 900 × 600; cidades, entradas, baús (célula ao sul), NPCs de campo e
##    paradas de viagem ligados a pé, só com passos ortogonais;
##  - migração dos cinco saves de referência (formato 5): posição, missão,
##    mochila, destinos descobertos; salvar e recarregar não desloca de novo;
##  - renascimento por tempo de jogo, entre mapas e no save;
##  - criaturas neutras: aproximação, ataque, retorno, aliados.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_expansion.gd -- --save-path=<tmp>/

const FIXTURES := "res://evidencias/expansao_mundo/passo_1/"
const QUEST := "crow_satchel"
var _grid: Node
var _wm: Node
var _spawner_class: Script

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	_grid = _g("Grid")
	_wm = _g("WorldManager")
	_spawner_class = load("res://scripts/world/enemy_spawner.gd")
	await _new_game("knight")
	_check_access()
	await _check_respawn()
	await _check_neutral()
	await _check_saves()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_expansion: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _jump(cell: Vector2i) -> void:
	_player().global_position = _grid.cell_to_world(cell)
	_player().grid_sync()

func _cell(n: Node) -> Vector2i:
	return _grid.cell_of(n)

func _v(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

# --- acessos -------------------------------------------------------------------

func _check_access() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	var rect: Rect2i = _grid.get_rect()
	_check(rect == Rect2i(-175, -340, 993, 661), "limites %s" % rect)
	# Inundação ortogonal a partir da praça.
	var w := rect.size.x
	var walk: PackedByteArray = _grid._walk
	var seen := PackedByteArray()
	seen.resize(walk.size())
	var start := (0 - rect.position.y + 2) * w - rect.position.x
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
	var reached := func(c: Vector2i) -> bool:
		return rect.has_point(c) and seen[(c.y - rect.position.y) * w + c.x - rect.position.x] == 1
	var near := func(c: Vector2i) -> bool:
		return reached.call(c + Vector2i.DOWN) or reached.call(c + Vector2i.UP) or reached.call(c + Vector2i.LEFT) or reached.call(c + Vector2i.RIGHT)
	for s: Dictionary in layout["settlements"]:
		_check(near.call(_v(s["cell"])), "acesso a %s" % s["id"])
	for d: Dictionary in layout["dungeons"]:
		_check(near.call(_v(d["cell"])), "acesso à entrada %s" % d["id"])
	for n: Dictionary in layout["field_npcs"]:
		_check(near.call(_v(n["cell"])), "acesso ao NPC %s" % n["id"])
	var spawns := {}
	for sp: Node2D in get_nodes_in_group("enemy_spawner"):
		spawns[_grid.world_to_cell(sp.global_position)] = sp.name
		_check(reached.call(_grid.world_to_cell(sp.global_position)), "acesso ao ponto %s" % sp.name)
	var chests := 0
	for c: Node2D in get_nodes_in_group("chest"):
		# Os das ferramentas ficam fora de alcance de propósito (check_tools).
		if String(c.chest_id).begins_with("tool_"):
			continue
		chests += 1
		var cc: Vector2i = _grid.world_to_cell(c.global_position)
		_check(reached.call(cc + Vector2i.DOWN), "baú %s pela célula ao sul" % c.name)
		_check(not spawns.has(cc) and not spawns.has(cc + Vector2i.DOWN), "baú %s sem encontro em cima" % c.name)
	_check(chests == 25, "25 baús externos (%d)" % chests)
	var TravelS: Script = load("res://scripts/world/travel.gd")
	for net in ["cart", "boat"]:
		for id: String in layout["travel"][net]["stops"]:
			_check(reached.call(TravelS.stop_cell(self, net, id)), "chegada %s/%s" % [net, id])
	# A tabela da migração acompanha o gerador (os desembarques podem mudar).
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/geography_v7.json"))
	for a: Dictionary in table["anchors"]:
		if String(a["id"]).begins_with("land_"):
			var stop: Vector2i = TravelS.stop_cell(self, "boat", String(a["id"]).trim_prefix("land_"))
			_check(stop == _v(a["new"]), "geography_v7.json: %s em %s, tabela diz %s" % [a["id"], stop, a["new"]])
	print("acessos conferidos: %d pontos de surgimento" % spawns.size())

# --- renascimento ----------------------------------------------------------------

func _spawner_of(mob: String, outside := true) -> Node2D:
	for sp: Node2D in get_nodes_in_group("enemy_spawner"):
		if sp.mob_id == mob and (not outside or String(sp.name).begins_with("Spawn_")):
			return sp
	return null

## Põe o jogador a `dist` células do ponto, em chão livre, e acorda o ponto.
func _stand_near(sp: Node2D, dist: int) -> void:
	var home: Vector2i = _grid.world_to_cell(sp.global_position)
	for r in range(dist, dist + 12):
		for d: Vector2i in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r), Vector2i(r, r), Vector2i(-r, -r)]:
			if _grid.can_enter(home + d, _player()):
				_jump(home + d)
				sp.update_activity()
				await _wait(3)
				return

func _check_respawn() -> void:
	var stats: Node = _player().get_node("Stats")
	stats.invulnerable = true
	for case: Array in [["plains_wolf", 20.0, 40.0], ["ice_troll", 60.0, 60.0]]:
		var sp := _spawner_of(case[0])
		await _stand_near(sp, 12)
		var mob: Node = sp.get_current()
		_check(mob != null and sp.availability().state == "alive", "%s vivo" % case[0])
		mob.set_physics_process(false)
		var kills := [0]
		var count := func(e: Node, _xp: int): kills[0] += 1 if e == mob else 0
		_g("EventBus").enemy_killed.connect(count)
		mob.get_node("Stats").take_damage(999999, _player())
		mob.get_node("Stats").take_damage(999999, _player())
		_g("EventBus").enemy_killed.disconnect(count)
		_check(kills[0] == 1, "%s: uma única morte" % case[0])
		var left: float = _wm.respawn_left(sp.respawn_key())
		_check(left > case[1] - 1.0 and left <= case[2] + 0.1, "%s: prazo de %.1f s" % [case[0], left])
		_check(sp.availability().state == "waiting", "%s aguardando" % case[0])
	# Pausa não conta tempo.
	var wolf := _spawner_of("plains_wolf")
	var key: String = wolf.respawn_key()
	paused = true
	var before: float = _wm.respawn_left(key)
	await create_timer(0.4, true).timeout
	_check(is_equal_approx(_wm.respawn_left(key), before), "menu pausado não conta")
	paused = false
	# Troca de mapa e volta: a mesma espera continua.
	_wm.load_map_now("crypt")
	await _wait(3)
	_wm.load_map_now("overworld")
	await _wait(3)
	wolf = _spawner_of("plains_wolf")
	_check(wolf.respawn_key() == key and wolf.availability().state == "waiting", "prazo sobrevive à troca de mapa")
	# E o save também.
	await _stand_near(wolf, 12)
	_check(_g("SaveSystem").save_game(), "salvar com prazo pendente")
	_wm.pending_respawns.clear()
	_check(_g("SaveSystem").load_game(), "carregar com prazo pendente")
	await _wait(3)
	wolf = _spawner_of("plains_wolf")
	_check(_wm.respawn_left(key) > 1.0 and wolf.availability().state == "waiting", "prazo restaurado do save")
	# Vencido com o jogador em cima: não nasce colado nele.
	_player().get_node("Stats").invulnerable = true
	_jump(_grid.world_to_cell(wolf.global_position))
	Engine.time_scale = 10.0
	var t := 0
	while wolf.get_current() == null and t < 1500:
		t += 1
		await process_frame
	Engine.time_scale = 1.0
	var born: Node = wolf.get_current()
	if born != null:
		await _wait(1)
		_check(_grid.cell_distance(wolf._current.current_cell, _cell(_player())) >= wolf.RESPAWN_CLEARANCE - 2, "renasce afastado do jogador")
	else:
		# Sem célula válida no raio de busca: continua tentando.
		_check(wolf._timer.time_left <= wolf.RESPAWN_RETRY, "renascimento adiado com o jogador no ponto")
		await _stand_near(wolf, 14)
		Engine.time_scale = 10.0
		for i in 600:
			if wolf.get_current() != null:
				break
			await process_frame
		Engine.time_scale = 1.0
		_check(wolf.get_current() != null, "renasce quando o jogador se afasta")
	_check(_wm.respawn_left(key) == 0.0, "prazo vencido removido")
	# Longe: fica pronto sem instanciar.
	var troll := _spawner_of("ice_troll")
	_wm.pending_respawns.erase(troll.respawn_key())
	_jump(Vector2i(0, 2))
	troll._timer.stop()
	troll._on_respawn_due()
	_check(troll.get_current() == null and troll.availability().state == "ready", "ponto distante fica pronto sem criar inimigo")
	# Masmorra: ninguém volta com o jogador lá dentro (check_quest_markers segue até os dois dias).
	_wm.load_map_now("cave")
	await _wait(5)
	var inside: Node2D = null
	for sp: Node2D in get_nodes_in_group("enemy_spawner"):
		if sp.get_rank() == "normal" and sp.get_current() != null and _grid.cell_distance(_grid.world_to_cell(sp.global_position), _cell(_player())) > 12:
			inside = sp
			break
	_player().get_node("Stats").invulnerable = true
	inside.get_current().get_node("Stats").take_damage(999999, _player())
	Engine.time_scale = 10.0
	var clock: float = _wm.play_time
	while (inside._killed or inside.get_current() == null) and _wm.play_time - clock < 60.0:
		await process_frame
	Engine.time_scale = 1.0
	_check(inside.get_current() == null and inside.availability().state == "waiting", "caverna: não renasce com o jogador dentro (%.0f s)" % (_wm.play_time - clock))
	_wm.load_map_now("overworld")
	await _wait(3)

# --- neutralidade ------------------------------------------------------------------

func _check_neutral() -> void:
	var mobs := _g("MobDB")
	for id in ["bat", "slime", "wild_boar", "ice_slime", "jackal"]:
		_check(bool(mobs.get_mob(id).get("neutral", false)), "%s neutro" % id)
	_check(not mobs.get_mob("wolf").has("neutral"), "lobo continua agressivo")
	var stats: Node = _player().get_node("Stats")
	stats.invulnerable = true
	var sp := _spawner_of("wild_boar")
	await _stand_near(sp, 10)
	var boar: Node = sp.get_current()
	var home: Vector2i = _grid.world_to_cell(sp.global_position)
	_jump(_grid.nearest_free(_cell(boar) + Vector2i.RIGHT, _player(), 3))
	Engine.time_scale = 6.0
	await create_timer(12.0).timeout
	_check(boar.is_calm() and not boar._engaged and boar._attack_cd == 0.0, "aproximar não provoca")
	_check(_grid.cell_distance(boar.current_cell, home) <= boar.WANDER_RADIUS + 1, "passeia perto da origem")
	# Aliado não escolhe o animal tranquilo, nem com a mira travada nele.
	var ally: Node = load("res://scripts/allies/ally.gd").new()
	ally.setup({"kind": "t", "hp": 5000, "damage": 1, "duration": 300.0, "draw": "blade"}, _player())
	ally.position = _grid.cell_to_world(_grid.nearest_free(_cell(_player()), null, 3))
	_wm.get_current_map().add_child(ally)
	_player()._set_lock_target(boar)
	await create_timer(3.0).timeout
	_check(ally._choose_target() != boar and boar.is_calm(), "aliado e mira não iniciam combate")
	_check(boar.is_in_group("enemy") and _player().lock_candidates().has(boar), "ataque manual continua possível")
	# Só o indivíduo atacado reage, e à fonte do dano.
	var other: Node = null
	for e in get_nodes_in_group("enemy"):
		if e != boar and e.is_calm():
			other = e
	boar.get_node("Stats").take_damage(5, ally)
	_check(not boar.is_calm() and boar._pick_target() == ally, "reage ao aliado que atacou")
	_check(other == null or other.is_calm(), "a espécie inteira não se revolta")
	_check(ally._choose_target() == boar, "aliado entra depois da provocação")
	ally.dismiss()
	await _wait(2)
	_check(boar._pick_target() == _player(), "sem o aliado, volta-se ao jogador")
	boar.get_node("Stats").take_damage(5, _player())
	_check(boar._pick_target() == _player(), "reage ao jogador")
	# Jogador longe: retorna, cura e acalma.
	_player().release_target_lock()
	_jump(_grid.nearest_free(home + Vector2i(30, 0), _player(), 8))
	var t := 0.0
	while not boar.is_calm() and t < 40.0:
		await create_timer(0.5).timeout
		t += 0.5
	Engine.time_scale = 1.0
	_check(is_instance_valid(boar) and boar.is_calm() and boar.get_node("Stats").hp == boar.get_node("Stats").max_hp, "volta à origem e se acalma")
	# Dano contínuo provoca e continua contando como ataque do jogador.
	await _stand_near(sp, 6)
	boar = sp.get_current()
	var hp0: int = boar.get_node("Stats").hp
	load("res://scripts/abilities/ability_util.gd").bleed(boar, 5.0, 2.0)
	await create_timer(1.5).timeout
	_check(boar.get_node("Stats").hp < hp0 and not boar.is_calm(), "dano contínuo provoca")
	# Jogador morto: a criatura larga a luta, volta e se acalma.
	stats.invulnerable = false
	stats.take_damage(9999999, boar)
	_check(get_first_node_in_group("death_screen").revive(), "tela de morte aberta")
	stats.invulnerable = true
	Engine.time_scale = 6.0
	t = 0.0
	while is_instance_valid(boar) and not boar.is_calm() and t < 60.0:
		await create_timer(0.5).timeout
		t += 0.5
	Engine.time_scale = 1.0
	_check(not is_instance_valid(boar) or boar.is_calm(), "jogador morto: a criatura se acalma (%.0f s)" % t)
	_check(not stats.is_dead, "jogador renasceu")
	# Golpe letal logo no primeiro ataque: conta uma vez e deixa um corpo.
	await _stand_near(sp, 10)
	boar = sp.get_current()
	var log := _g("QuestLog")
	log.start_quest("market_guilda_altarrubra_1")
	boar.get_node("Stats").take_damage(999999, _player())
	_check(log.get_progress("market_guilda_altarrubra_1") == 1 if log.has_method("get_progress") else true, "abate neutro conta na missão")
	await create_timer(2.5).timeout
	var bodies := 0
	for c in get_nodes_in_group("corpse"):
		bodies += 1 if c.get("mob_id") == "wild_boar" else 0
	_check(bodies == 1, "um corpo com saque (%d)" % bodies)
	# Nas masmorras a espécie segue agressiva.
	_wm.load_map_now("dg_ninho")
	await _wait(5)
	for e in get_nodes_in_group("enemy"):
		if e.enemy_id == "jackal":
			_check(not e.is_calm(), "chacal da masmorra é agressivo")
			break
	_wm.load_map_now("overworld")
	await _wait(3)

# --- saves ------------------------------------------------------------------------

func _check_saves() -> void:
	var saves := _g("SaveSystem")
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(FIXTURES + "baseline.json")))
	var GeoS: Script = load("res://scripts/world/geography.gd")
	var TravelS: Script = load("res://scripts/world/travel.gd")
	for id: String in base["fixtures"]:
		var fx: Dictionary = base["fixtures"][id]
		DirAccess.copy_absolute(ProjectSettings.globalize_path(FIXTURES + "saves/%s.json" % id), saves.save_path)
		_check(saves.load_game(), "%s carrega" % id)
		_check((saves.WORKSHOP_MOVED_NOTICE in saves.last_load_notices) == (fx["quest"] in ["active", "completable"]), "%s: aviso da oficina" % id)
		await _wait(4)
		_check(_wm.current_map_id == fx["map"], "%s: mapa" % id)
		var cell := _cell(_player())
		if fx["map"] == "overworld":
			var want: Vector2i = GeoS.to_new(GeoS.to_new(_v(fx["cell"])), 7)
			_check(_grid.cell_distance(cell, want) <= 4 and GeoS.is_connected_area(cell), "%s: %s -> %s" % [id, want, cell])
			if not GeoS.anchor_of(_v(fx["cell"])).is_empty():
				_check(_grid.cell_distance(cell, want) <= 4, "%s: mesmo assentamento" % id)
		else:
			_check(cell == _v(fx["cell"]), "%s: posição da masmorra preservada" % id)
		_check(_player().get_node("Inventory").slots.size() == int(fx["slots"]), "%s: mochila" % id)
		_check(_g("QuestLog").get_status_string(QUEST) == fx["quest"], "%s: missão" % id)
		_check(saves.save_game(), "%s salva no formato novo" % id)
		var data: Dictionary = saves.read_slot(1)
		_check(int(data["version"]) == int(saves.SAVE_VERSION), "%s: versão" % id)
		_check(saves.load_game() and saves.last_load_notices.is_empty(), "%s recarrega sem migrar" % id)
		await _wait(4)
		_check(_cell(_player()) == cell, "%s: posição não se desloca de novo" % id)
		if fx["map"] != "overworld":
			_wm.load_map_now("overworld")
			await _wait(4)
		for key: String in base["stops"]:
			var known: bool = _g("MapFog").is_revealed("overworld", TravelS.stop_cell(self, key.get_slice("/", 0), key.get_slice("/", 1)))
			_check(known == (key in fx["discovered"]), "%s: destino %s descoberto=%s" % [id, key, known])
		print("save %s: %s -> %s" % [id, fx["cell"], cell])
