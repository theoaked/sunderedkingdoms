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
		for service in ["armas","armaduras","magia","pocoes","guilda","banco"]:
			var npc: Node2D = npcs["market_" + service + "_" + city.id]
			var counter := _cell(npc) + Vector2i.DOWN
			var path: Array = grid.find_path(plaza, counter, null, true)
			_check(not path.is_empty() and path.back() == counter, "Rota até " + npc.npc_id)
			if service not in ["banco","guilda"]:
				npc.interact(_player())
				await _wait(2)
				dialog.choices_box.get_child(0).pressed.emit()
				_check(panel.visible and panel.buy_list.get_child_count() >= 4 and not panel._bank_mode, npc.npc_id)
				await _wait(2)
				panel._close()
	if not _shots.is_empty():
		await _teleport(_cell(npcs.market_guilda_solmorto) + Vector2i.DOWN)
		await create_timer(2.2).timeout
		npcs.market_guilda_solmorto.interact(_player())
		await _shot("contrato.png")
		dialog._close()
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

func _check_guilds(npcs: Dictionary, dialog: Node) -> void:
	var logbook := _g("QuestLog")
	var enemy = load("res://scripts/enemies/enemy.gd").new()
	var locator = load("res://scenes/ui/quest_target.gd")
	for key: String in npcs:
		if not key.begins_with("market_guilda_"):
			continue
		var npc: Node2D = npcs[key]
		var page: Dictionary = _g("DialogueDB").get_dialogue(npc.dialogue_id)
		_check(page.contracts.size() == 2 and not logbook.is_available(page.contracts[1]), "Sequência " + key)
		npc.interact(_player())
		for id: String in page.contracts:
			await _wait(2)
			var q: Dictionary = _g("QuestDB").get_quest(id)
			_check(dialog.visible and dialog.lines_label.text.contains(q.name), "Oferta " + id)
			dialog.choices_box.get_child(0).pressed.emit()
			_check(logbook.get_status_string(id) == "active", "Aceite " + id)
			var target: Dictionary = locator.find_target(self, id, npc.position)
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
				_check(_inv().has_item(gift.item_id, int(gift.count)), "Elixir regional " + id)
		_check(dialog.lines_label.text == page.thanks, "Encerramento " + key)
		dialog._close()
	enemy.free()
