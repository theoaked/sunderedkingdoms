extends "res://tools/check_quest_content.gd"
## Casos difíceis das etapas: ordem errada, interrupção, período, prazo,
## escolta perdida, defesa abandonada, caça que some, salvar no meio,
## decisão com consequência, contratos, diário e HUD.
## Godot --headless --path . --script res://tools/check_quest_steps.gd -- --save-path=<pasta temporária>/ [--shots=<pasta>]

func _files() -> Array:
	return []

func _check_data(_ids: Array) -> void:
	pass

func _in_order(_ids: Array) -> Array:
	return ["contratos"]

func _begin(id: String, step := 0) -> Dictionary:
	log_.deserialize({})
	for r: String in _reqs(id):
		_mark_done(r)
	_expect(log_.start_quest(id), id + ": aceite")
	if step > 0:
		log_._enter_step(id, step)
	await _close()
	if world.current_map_id != "overworld":
		world.load_map_now("overworld")
		await _wait_frames(4)
	return log_.objective(id)

func _cell(info: Dictionary, key := "cell") -> Vector2i:
	return Vector2i(int(info[key][0]), int(info[key][1]))

func _live(id: String) -> Dictionary:
	return _quest_world().state_of(id)

func _play(_id: String) -> void:
	await _ordered()
	await _hold_and_period()
	await _deadline()
	await _escort()
	await _defense()
	await _bounty()
	await _choices()
	await _contracts()
	await _old_save()
	await _screens()

func _ordered() -> void:
	var id := "morning_scale"
	var step := await _begin(id)
	await _goto(_cell(step.points[0]))
	await _wait_until(func() -> bool: return _built(id, step))
	_live(id).nodes[0].interact(player)
	_expect(log_.used_points(id) == [0] and log_.get_progress(id) == 1, "ordem: primeiro ponto")
	_expect(saves.save_game(), "ordem: salvar no meio")
	log_.use_point(id, 2)
	_expect(log_.used_points(id).is_empty() and log_.get_progress(id) == 0, "ordem: erro volta ao começo")
	_expect(saves.load_game(), "ordem: carregar")
	await _wait_frames(6)
	player = current_scene.get_node("Player")
	panel = current_scene.get_node("DialoguePanel")
	var now: Dictionary = log_.objective(id)
	_expect(log_.used_points(id).map(func(v: Variant) -> int: return int(v)) == [0], "ordem: ponto feito volta do save (%s)" % str(log_.used_points(id)))
	await _wait_until(func() -> bool: return _built(id, now))
	_expect(not _live(id).nodes[0].can_interact() and _live(id).nodes[1].can_interact(), "ordem: ponto feito não repete depois de carregar")
	_expect(log_.use_point(id, 1).is_empty() and log_.use_point(id, 2).is_empty() and log_.get_status(id) == 2, "ordem: conclui depois de carregar")

func _hold_and_period() -> void:
	var id := "market_guilda_bastiao_3"
	var step := await _begin(id)
	clock.set_hour(9.0)
	await _goto(_cell(step.points[0]))
	await _wait_until(func() -> bool: return _built(id, step))
	var node: Node = _live(id).nodes[0]
	node.interact(player)
	await create_timer(float(step.hold) + 0.5).timeout
	_expect(log_.used_points(id).is_empty(), "período: recusa de manhã")
	clock.set_hour(21.0)
	node.interact(player)
	await create_timer(0.3).timeout
	_expect(node._progress > 0.0, "espera: em andamento")
	await _goto(_cell(step.points[0]) + Vector2i(1, 1))
	await _wait_frames(3)
	_expect(node._progress < 0.0 and log_.used_points(id).is_empty(), "espera: andar interrompe")
	node.interact(player)
	await create_timer(0.3).timeout
	bus.player_damaged.emit(1, null)
	_expect(node._progress < 0.0, "espera: dano interrompe")
	node.interact(player)
	_expect(await _wait_until(func() -> bool: return log_.used_points(id) == [0]), "espera: conclui à noite")

func _deadline() -> void:
	var id := "hot_bread_run"
	await _begin(id)
	var left: float = log_.time_left(id)
	_expect(left > 100.0 and left <= 130.0, "prazo: começa em 130 min (%s)" % left)
	_expect(log_.describe_progress(id).contains("resta"), "prazo: aparece no texto")
	var hud := current_scene.get_node("HUD")
	var before: String = hud.quest_progress_label.text
	await create_timer(3.0).timeout
	_expect(hud.quest_progress_label.text != before, "prazo: corre no HUD")
	_expect(saves.save_game() and saves.load_game(), "prazo: salvar e carregar")
	await _wait_frames(6)
	player = current_scene.get_node("Player")
	panel = current_scene.get_node("DialoguePanel")
	_expect(log_.time_left(id) > 0.0 and log_.time_left(id) < left, "prazo: continua depois de carregar")
	clock.minutes += 200.0
	_expect(await _wait_until(func() -> bool: return not log_.failure(id).is_empty()), "prazo: falha")
	await _talk("musgo_ancia")
	_expect(not _labels().any(func(l: String) -> bool: return l.contains("pão")), "prazo: sem entrega depois da falha")
	await _talk("inn_keeper_bastiao")
	_expect(await _press("Tentar de novo"), "prazo: oferece nova tentativa (%s)" % str(_labels()))
	await _press("Vou tentar de novo")
	_expect(log_.is_live(id) and log_.time_left(id) > 100.0, "prazo: recomeça")
	await _close()

func _escort() -> void:
	var id := "forest_patient"
	var step := await _begin(id)
	await _goto(_cell(step))
	await _wait_until(func() -> bool: return _built(id, step))
	_live(id).nodes[0].interact(player)
	await process_frame
	var guest: Node2D = _live(id).escort
	_expect(is_instance_valid(guest) and guest.is_in_group("ally"), "escolta: acompanha")
	# Segue o jogador a pé.
	var from := Vector2i(grid.cell_of(guest))
	await _goto(from + Vector2i(9, 0))
	_expect(await _wait_until(func() -> bool: return is_instance_valid(guest) and grid.cell_distance(grid.cell_of(guest), from) >= 3, 10.0), "escolta: anda atrás do jogador")
	# Longe demais: fica para trás.
	await _goto(_cell(step) + Vector2i(60, 0))
	_expect(await _wait_until(func() -> bool: return not is_instance_valid(_live(id).escort)), "escolta: fica para trás")
	_expect(log_.is_live(id) and log_.step_index(id) == 0, "escolta: missão continua")
	await _goto(_cell(step))
	await create_timer(0.4).timeout
	_expect(_live(id).nodes[0].can_interact(), "escolta: pode recomeçar")
	_live(id).nodes[0].interact(player)
	await process_frame
	guest = _live(id).escort
	guest.stats.take_damage(999999, null)
	await create_timer(0.4).timeout
	_expect(log_.step_index(id) == 0 and log_.get_status(id) == 1 and _live(id).nodes[0].can_interact(), "escolta: morte permite recomeçar")

func _defense() -> void:
	var id := "night_watch"
	var step := await _begin(id)
	clock.set_hour(21.0)
	await _goto(_cell(step))
	await _wait_until(func() -> bool: return _built(id, step))
	var live := _live(id)
	live.nodes[0].interact(player)
	await _wait_frames(2)
	_expect(live.fight and live.mobs.size() == 2, "defesa: primeira onda")
	_slay(live.mobs)
	_expect(await _wait_until(func() -> bool: return log_.get_progress(id) == 1), "defesa: progresso por onda")
	await _goto(_cell(step) + Vector2i(0, 60))
	_expect(await _wait_until(func() -> bool: return not live.fight), "defesa: abandonar encerra")
	_expect(log_.get_progress(id) == 0 and live.mobs.is_empty() and live.nodes[0].can_interact(), "defesa: volta ao começo")
	await _goto(_cell(step))
	live.nodes[0].interact(player)
	await _wait_frames(2)
	bus.player_died.emit()
	_expect(not live.fight and log_.get_status(id) == 1, "defesa: morte do jogador recomeça")

func _bounty() -> void:
	var id := "market_guilda_bastiao_5"
	var step := await _begin(id)
	clock.set_hour(9.0)
	await _goto(_cell(step) + Vector2i(8, 0))
	await create_timer(1.0).timeout
	_expect(not _live(id).has("prey"), "caça: só à noite")
	clock.set_hour(21.0)
	_expect(await _wait_until(func() -> bool: return _live(id).has("prey")), "caça: surge à noite")
	var prey: Node2D = _live(id).prey
	_expect(String(prey.get_meta("title")) == "Dente-Cinzento" and _live(id).mobs.size() == 4, "caça: com nome e guarda")
	await _goto(_cell(step) + Vector2i(75, 0))
	_expect(await _wait_until(func() -> bool: return not _live(id).has("prey")), "caça: some se o jogador foge")
	_expect(log_.is_live(id), "caça: missão continua")

func _choices() -> void:
	log_.deserialize({})
	for r in ["court_bastiao_3", "court_bastiao_2"]:
		_mark_done(r)
	_expect(not log_.is_available("after_cut") and not log_.is_available("after_spare"), "decisão: antes, nada")
	var id := "court_bastiao_4"
	log_.start_quest(id)
	log_._enter_step(id, 2)
	_expect(db.reward_text(id).contains("conforme a sua decisão"), "decisão: recompensa avisa")
	_expect(log_.choose(id, "poupar") and log_.get_status(id) == 2, "decisão: aceita")
	_expect(log_.complete_quest(id) and log_.choice_text(id) == "Machado nenhum por um ano.", "decisão: fica no diário")
	_expect(log_.is_available("after_spare") and not log_.is_available("after_cut"), "decisão: abre só a consequência dela")
	var inv := player.get_node("Inventory")
	_expect(inv.has_item("grove_totem", 1) and not inv.has_item("lumber_greataxe", 1), "decisão: recompensa certa")
	var base: Dictionary = db.reward("ledger_ghost")
	_expect(int(db.reward("ledger_ghost", "contar").xp) == int(base.xp) + roundi(900 * db.QUEST_XP), "decisão: extra soma")

func _contracts() -> void:
	log_.deserialize({})
	var script: Script = load("res://scripts/npcs/contracts.gd")
	var giver := "market_guilda_bastiao"
	var ids: Array = script.offers("bastiao").map(func(o: Dictionary) -> String: return o.id)
	_expect(ids.size() == 3, "contratos: três por dia")
	for id: String in ids:
		_expect(script.accept(giver, id) and not script.accept(giver, id), "contratos: aceita uma vez")
	_expect(script.open_count() == 3 and not script.accept("market_guilda_altarrubra", script.offers("altarrubra")[0].id), "contratos: limite de três")
	var first: String = ids[0]
	var text: String = log_.describe_progress(first)
	_expect(saves.save_game() and saves.load_game(), "contratos: salvar e carregar")
	await _wait_frames(6)
	player = current_scene.get_node("Player")
	panel = current_scene.get_node("DialoguePanel")
	_expect(log_.is_live(first) and log_.describe_progress(first).get_slice("·", 0) == text.get_slice("·", 0), "contratos: volta do save")
	var tab: Control = get_first_node_in_group("character_menu").find_child("QuestsTab", true, false)
	tab.on_tab_shown()
	tab._show(first)
	_expect(tab._abandon.visible, "contratos: botão de abandonar")
	tab._abandon.pressed.emit()
	_expect(log_.is_live(first), "contratos: pede confirmação")
	tab._abandon.pressed.emit()
	_expect(log_.get_status(first) == 0 and not db.has_quest(first), "contratos: abandonado")
	_expect(first in log_.contracts_taken, "contratos: não volta ao quadro hoje")
	_expect(not log_.abandon("rat_problem"), "contratos: missão comum não se abandona")

## Partidas de antes das etapas: só status e progresso.
func _old_save() -> void:
	log_.deserialize({"quests": {"wolf_hunt": {"status": 1, "progress": 2}, "rat_problem": {"status": 3, "progress": 3}},
		"wolf_hunt": {"status": 1, "progress": 2}, "rat_problem": {"status": 3, "progress": 3}})
	_expect(log_.get_progress("wolf_hunt") == 2 and log_.get_status("rat_problem") == 3, "partida antiga: progresso")
	var enemy: Node = load("res://scripts/enemies/enemy.gd").new()
	enemy.enemy_id = "wolf"
	bus.enemy_killed.emit(enemy, 0)
	bus.enemy_killed.emit(enemy, 0)
	enemy.free()
	_expect(log_.get_status("wolf_hunt") == 2, "partida antiga: conclui")
	_expect(log_.is_available("grave_flowers"), "partida antiga: abre as novas")

func _screens() -> void:
	Engine.time_scale = 1.0
	log_.deserialize({})
	for f: String in super._files():
		for id: String in JSON.parse_string(FileAccess.get_file_as_string(MAPS_DIR + "/" + f)):
			if id.begins_with("court_bastiao") or id.begins_with("market_guilda_bastiao_3") or f == "saga.json" and id < "star_5" or f == "porto_bruma.json" and not id.begins_with("court"):
				_mark_done(id)
	for id in ["court_bastiao_1", "court_bastiao_2", "market_guilda_bastiao_1", "market_guilda_bastiao_2"]:
		_mark_done(id)
	log_._state["court_bastiao_4"]["choice"] = "poupar"
	log_._state["court_bastiao_6"] = {"status": 1, "progress": 0, "step": 1, "done": []}
	log_._state["star_5"] = {"status": 1, "progress": 1, "step": 0, "done": [0]}
	log_.start_quest("hot_bread_run")
	var menu := get_first_node_in_group("character_menu")
	await _wait_frames(3)
	await _shot("hud_prazo")
	menu.open_tab("quests")
	await _wait_frames(4)
	var tab: Control = menu.find_child("QuestsTab", true, false)
	tab._show("court_bastiao_6")
	_expect(tab._body.text.contains("Etapa 2 de 3"), "diário: etapa atual")
	await _wait_frames(2)
	await _shot("diario_etapas")
	tab._show("court_bastiao_4")
	_expect(tab._body.text.contains("Sua decisão"), "diário: decisão")
	menu.open_tab("ranks")
	await _wait_frames(4)
	await _shot("ranks")
	if menu.has_method("close"):
		menu.close()
	await _wait_frames(3)
	log_.deserialize({})
	for page: Array in [["court_bastiao", ""], ["market_guilda_bastiao", "Contratos do dia"], ["bastiao_tito", "Missão: "], ["inn_keeper_bastiao", ""]]:
		for id in ["court_bastiao_1", "court_bastiao_2", "market_guilda_bastiao_1", "market_guilda_bastiao_2"]:
			_mark_done(id)
		await _talk(page[0])
		if not String(page[1]).is_empty():
			await _press(page[1])
		await _wait_frames(3)
		await _shot("conversa_" + String(page[0]))
	await _close()
