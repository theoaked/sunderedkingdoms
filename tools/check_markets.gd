extends "res://tools/check_cities_v7.gd"
## godot --headless --path . --script res://tools/check_markets.gd -- --save-path=<pasta temporária>/

func _run() -> void:
	var saves := _g("SaveSystem")
	if saves.is_default_path():
		printerr("Informe uma pasta temporária para --save-path.")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_shots)
	_Debug = load("res://scripts/globals/debug_mode.gd")
	await _new_game()
	# Altarrubra começa sem rainha (ver check_regencia.gd); aqui Dahlia já reina.
	_g("Story").legacy_crown = true
	_g("Story").touch(true)
	await _wait(3)
	_Debug.godmode = true
	var panel := _shop_panel()
	var dialog := _main.get_node("DialoguePanel")
	var grid := _g("Grid")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var npcs := {}
	for npc in get_nodes_in_group("npc"):
		npcs[npc.npc_id] = npc
	for city in layout.settlements:
		if city.type not in ["city","port"]:
			continue
		var plaza := Vector2i(city.cell[0],city.cell[1])
		var throne := _cell(npcs["court_" + city.id]) + Vector2i.DOWN
		var approach: Array = grid.find_path(plaza, throne, null, true)
		_check(not approach.is_empty() and approach.back() == throne, "Chegar ao trono de " + city.id)
		for prefix in ["court_", "market_guilda_"]:
			var host: Node2D = npcs[prefix + city.id]
			var clerk: Node2D = npcs["rank_" + host.npc_id]
			var post := _cell(clerk)
			var counter := post + Vector2i.DOWN
			var path: Array = grid.find_path(plaza, counter, null, true)
			_check(_tile_free(post) and not path.is_empty() and path.back() == counter,
				"Intendente acessível em " + host.npc_id)
			_check(_player().find_interactable_near(grid.cell_to_world(counter), -1) == clerk,
				"Interação com o intendente em " + host.npc_id)
			_check(_player().find_interactable_near(grid.cell_to_world(_cell(host) + Vector2i.DOWN), -1) == host,
				"Interação com o líder em " + host.npc_id)
			var page: Dictionary = _g("DialogueDB").get_dialogue(clerk.dialogue_id)
			_check(clerk.shop_id == clerk.npc_id and page.choices[0].action == "open_shop"
				and page.choices[0].shop_id == clerk.shop_id, "Oferta de " + clerk.npc_id)
		for side in [-1, 1]:
			var post := throne + Vector2i(2 * side, 0)
			var guard = _main.get_node("World/TownLife")._claimed.get(post)
			_check(guard != null and guard.stops.size() == 1 and grid.can_enter(post)
				and guard.actor.get_meta("appearance_id") == "folk_watch_" + city.id
				and _g("DialogueDB").has_dialogue(guard.actor.dialogue_id),
				"Guarda ao lado do trono de %s em %s" % [city.id, post])
		for service in ["armas","armaduras","magia","pocoes","guilda","banco","couro"]:
			var npc: Node2D = _keeper(service, city.id)
			var counter := _cell(npc) + Vector2i.DOWN
			var path: Array = grid.find_path(plaza, counter, null, true)
			_check(not path.is_empty() and path.back() == counter, "Rota até " + npc.npc_id)
			if service not in ["banco","guilda","couro"]:
				npc.interact(_player())
				await _wait(2)
				_open_shop(npc, dialog)
				_check(panel.visible and panel.buy_list.get_child_count() >= 4 and not panel._bank_mode, npc.npc_id)
				await _wait(2)
				panel._close()
	# Duna não é capital, mas a oficina de Baltar precisa de balcão acessível.
	for city in layout.settlements:
		if city.id == "duna":
			var counter := _cell(npcs.market_couro_duna) + Vector2i.DOWN
			var path: Array = grid.find_path(grid.nearest_free(Vector2i(city.cell[0],city.cell[1]), null, 6), counter, null, true)
			_check(not path.is_empty() and path.back() == counter, "Rota até a oficina de Baltar")
	if not _shots.is_empty():
		await _teleport(_cell(npcs.market_guilda_solmorto) + Vector2i.DOWN)
		await create_timer(2.2).timeout
		npcs.market_guilda_solmorto.interact(_player())
		await _shot("contrato.png")
		dialog._close()
	# O ponto inicial do jogador no centro da praça também é parada da ronda.
	await _teleport(_cell(npcs.market_couro_bastiao) + Vector2i.DOWN)
	_check_routes()
	await _check_guilds(npcs, dialog)
	_clear_inventory()
	var inv := _inv()
	inv.add_item("health_potion", 110)
	inv.add_item("oak_staff", 1)
	await _teleport(_cell(npcs.market_banco_bastiao) + Vector2i.DOWN)
	if not _shots.is_empty():
		await create_timer(2.2).timeout
	npcs.market_banco_bastiao.interact(_player())
	dialog.choices_box.get_child(0).pressed.emit()
	_check(panel.visible and panel._bank_mode, "Abrir banco no Bastião")
	panel.sell_list.get_child(0).get_child(-1).pressed.emit()
	await _wait(2)
	_check(inv.bank.get("health_potion") == 1 and inv.count_item("health_potion") == 109, "Depósito unitário")
	panel._all_units.button_pressed = true
	panel.sell_list.get_child(0).get_child(-1).pressed.emit()
	await _wait(2)
	_check(inv.bank.get("health_potion") == 110 and not inv.has_item("health_potion"), "Depósito de duas pilhas")
	await _shot("cofre.png")
	panel._close()
	_check(saves.save_game(), "Salvar com cofre")
	inv.deserialize({})
	_check(inv.bank.is_empty(), "Save antigo sem cofre")
	_check(saves.load_game(), "Carregar cofre")
	await _wait(5)
	inv = _inv()
	_check(inv.bank.get("health_potion") == 110 and inv.has_item("oak_staff"), "Cofre persistente")
	var branch: Node2D
	for npc in get_nodes_in_group("npc"):
		if npc.npc_id == "market_banco_fortefrio":
			branch = npc
	await _teleport(_cell(branch) + Vector2i.DOWN)
	branch.interact(_player())
	dialog.choices_box.get_child(0).pressed.emit()
	_check(panel.visible and panel._bank_mode, "Abrir em Fortefrio")
	inv.add_item("rusty_sword", inv.slots.size() - 1)
	_check(not inv.withdraw("health_potion") and inv.bank.get("health_potion") == 110, "Mochila cheia")
	inv.remove_item("rusty_sword", 1)
	_check(not inv.withdraw("health_potion",110) and not inv.has_item("health_potion"), "Sem retirada parcial")
	inv.remove_item("rusty_sword", 1)
	await _wait(2)
	panel._all_units.button_pressed = true
	panel.buy_list.get_child(0).get_child(-1).pressed.emit()
	_check(inv.bank.is_empty() and inv.count_item("health_potion") == 110, "Retirada entre cidades")
	_check(not inv.deposit("health_potion", -1) and not inv.withdraw("health_potion"), "Saldos válidos")
	panel._close()
	_Debug.godmode = false
	_main.queue_free()
	await _wait(3)
	print("check_markets: %d ok, %d falhas" % [_oks,_fails.size()])
	quit(1 if _fails.size() else 0)

## Quem atende no prédio do ofício.
func _keeper(service: String, city: String) -> Node2D:
	for b: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/house_furniture.json")).buildings:
		if b.get("use", "") == service and b.place == city:
			var lot := Rect2i(int(b.origin[0]), int(b.origin[1]), int(b.size[0]), int(b.size[1]))
			for npc: Node2D in get_nodes_in_group("npc"):
				if lot.has_point(_cell(npc)) and not String(npc.npc_id).begins_with("rank_") and (service != "guilda" or String(npc.npc_id).begins_with("market_guilda_")):
					return npc
	return null

func _open_shop(npc: Node2D, dialog: Node) -> void:
	for choice: Dictionary in _g("DialogueDB").get_dialogue(npc.dialogue_id).choices:
		if choice.action == "open_shop":
			for button: Node in dialog.choices_box.get_children():
				if button is Button and button.text.contains(choice.label):
					button.pressed.emit()
					return

func _check_routes() -> void:
	var grid := _g("Grid")
	var wr := _g("WorldRegions")
	var life := _main.get_node("World/TownLife")
	var positions := {}
	var moving := 0
	var guards := 0
	for w in life._people:
		var id: String = w.actor.npc_id
		_check(w.actor.collision_layer == 0, "sem bloquear " + id)
		if w.actor.get_meta("resident") in ["watch","patrol"]:
			guards += 1
		for i in w.stops.size():
			var path: Array = grid.find_path(w.stops[i-1],w.stops[i],null,true)
			_check(not path.is_empty() and path.back() == w.stops[i], "rota %s %d até %s" % [id,i,w.stops[i]])
			var safe := true
			for cell in path:
				if not wr.is_safe(wr.region_at("overworld",cell)):
					safe = false
			_check(safe, "ronda na cidade " + id)
		if w.stops.size()>1:
			positions[id] = w.actor.position
	_check(guards == 60 and positions.size() == 121, "postos, rondas e moradores")
	# Simula várias voltas, incluindo as pausas quando duas rotas se cruzam.
	var visited := {}
	for i in 3200:
		for w in life._people:
			if w.stops.size() > 1:
				life._walk(w,0.1)
				if w.actor.get_meta("resident") == "patrol" and w.actor.position == grid.cell_to_world(w.target):
					visited[[w.actor.npc_id,w.target]] = true
		if life._claimed.size() != life._people.size():
			_check(false, "dois moradores reservaram a mesma posição")
			break
	for w in life._people:
		if w.actor.get_meta("resident") == "patrol":
			for stop in w.stops:
				_check(visited.has([w.actor.npc_id,stop]), "ronda completa %s em %s" % [w.actor.npc_id,stop])
		if positions.has(w.actor.npc_id) and w.actor.position != positions[w.actor.npc_id]:
			moving += 1
	_check(moving > 90, "movimento de moradores nas cidades e vilarejos")

func _check_guilds(npcs: Dictionary, dialog: Node) -> void:
	var logbook := _g("QuestLog")
	var enemy = load("res://scripts/enemies/enemy.gd").new()
	var locator = load("res://scenes/ui/quest_target.gd")
	for key: String in npcs:
		if not key.begins_with("market_guilda_") and not key.begins_with("court_"):
			continue
		var npc: Node2D = npcs[key]
		var page: Dictionary = _g("DialogueDB").get_dialogue(npc.dialogue_id)
		_check(page.contracts.size() == 6 and not logbook.is_available(page.contracts[1]), "Sequência " + key)
		npc.interact(_player())
		# As quatro últimas têm etapas próprias: check_quest_content joga cada uma.
		for id: String in page.contracts.slice(0, 2):
			await _wait(2)
			var q: Dictionary = _g("QuestDB").get_quest(id)
			_check(dialog.visible and dialog.lines_label.text.contains(q.name), "Oferta " + id)
			dialog.choices_box.get_child(0).pressed.emit()
			_check(logbook.get_status_string(id) == "active", "Aceite " + id)
			var target: Dictionary = locator.find_target(self, id, npc.position)
			if q.objective.type == "collect":
				_check(target.get("kind") == "exit" and target.node.target_map == q.marker_map, "rota real " + id)
				var drops := false
				for mob in ["raiz_mae","bispo_ossudo","capitao_afogado","rei_sem_nome","wyrm_branco"]:
					enemy.enemy_id = mob
					for entry in enemy.roll_loot():
						if entry.item_id == q.objective.target:
							drops = true
							_inv().add_item(entry.item_id,1)
				_check(drops, "relíquia do chefe " + id)
			else:
				_check(target.get("kind") == "spawner", "Alvo " + id)
				enemy.enemy_id = q.objective.target
				for n in int(q.objective.count):
					_g("EventBus").enemy_killed.emit(enemy, 0)
			var gold: int = _inv().gold
			npc.interact(_player())
			await _wait(2)
			dialog.choices_box.get_child(0).pressed.emit()
			_check(logbook.get_status_string(id) == "completed" and not logbook.complete_quest(id), "Entrega única " + id)
			_check(_inv().gold == gold + int(q.reward.gold), "Ouro " + id)
			for gift in q.reward.get("items", []):
				_check(_inv().has_item(gift.item_id, int(gift.count)), "Recompensa regional " + id)
		for id: String in page.contracts.slice(2):
			logbook._state[id] = {"status": 3, "progress": 0, "step": 0}
		npc.interact(_player())
		await _wait(2)
		_check(dialog.lines_label.text.contains(_g("DialogueDB").get_dialogue(npc.dialogue_id).thanks), "Encerramento " + key)
		dialog._close()
		var clerk: Node2D = npcs["rank_" + key]
		clerk.interact(_player())
		await _wait(2)
		dialog.choices_box.get_child(0).pressed.emit()
		var panel := _shop_panel()
		_check(panel.visible and panel._shop_data.get("faction") == key
			and panel._shop_data.stock.size() == 6, "Loja do intendente após entregas em " + key)
		panel._close()
	enemy.free()
