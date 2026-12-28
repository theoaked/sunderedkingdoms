extends "res://tools/check_save_menu.gd"
## Godot --headless --path . --script res://tools/check_reputation.gd -- --save-path=<pasta temporária>/

func _run() -> void:
	if not _prepare():
		return
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames()
	# Altarrubra começa sem rainha (ver check_regencia.gd); aqui Dália já reina.
	root.get_node("Story").legacy_crown = true
	root.get_node("Story").touch(true)
	await _wait_frames()
	var rep := root.get_node("Reputation")
	var journal := root.get_node("QuestLog")
	var db := root.get_node("QuestDB")
	var shops := root.get_node("ShopDB")
	var bus := root.get_node("EventBus")
	var panel := current_scene.get_node("ShopPanel")
	var inv := current_scene.get_node("Player/Inventory")
	var enemy = load("res://scripts/enemies/enemy.gd").new()
	var unique := {}
	inv.add_item("gold_coin", 50000)
	_check(rep.factions().size() == 10, "dez reputações")
	for id: String in rep.factions():
		var shop := "rank_" + id
		var catalog: Array = rep.stock(id)
		_check(catalog.size() == 2 and shops.get_shop(shop).stock.is_empty(), "catálogo inicial " + id)
		var level := 0
		for quest: String in rep.quest_ids(id).slice(0, 2):
			var obj: Dictionary = db.get_quest(quest).objective
			_check(db.reward_text(quest).contains("reputação"), "oferta " + quest)
			_check(journal.start_quest(quest), "aceite " + quest)
			if obj.type == "kill":
				enemy.enemy_id = obj.target
				for n in int(obj.count):
					bus.enemy_killed.emit(enemy, 0)
			else:
				inv.add_item(obj.target, int(obj.count))
			_check(rep.rank(id) == level, "aguarda entrega " + id)
			var entry: Dictionary = catalog[level]
			var item: String = entry.item_id
			var price := int(entry.price)
			_check(not unique.has(item) and int(entry.rank) == level + 1, "exclusivo " + item)
			unique[item] = true
			bus.shop_requested.emit(shop)
			var gold: int = inv.gold
			_check(panel.buy_list.get_child(level).get_child(-1).disabled, "bloqueado " + item)
			panel._on_buy_pressed(item, price)
			_check(inv.gold == gold and not inv.has_item(item), "recusou compra " + item)
			panel._close()
			_check(journal.complete_quest(quest) and not journal.complete_quest(quest), "entrega única " + quest)
			level += 1
			_check(rep.rank(id) == level and shops.get_shop(shop).stock.size() == level, "promoção " + id)
			bus.shop_requested.emit(shop)
			gold = inv.gold
			panel._on_buy_pressed(item, 0)
			_check(inv.gold == gold and not inv.has_item(item), "valida preço " + item)
			var button: Button = panel.buy_list.get_child(level-1).get_child(-1)
			_check(not button.disabled, "liberado " + item)
			button.pressed.emit()
			_check(inv.gold == gold - price and inv.has_item(item), "compra " + item)
			inv.remove_item(item, 1)
			panel._close()
			await process_frame
		# Postos 3 a 6: privilégios da cidade.
		var city := id.trim_prefix("court_").trim_prefix("market_guilda_")
		for quest: String in rep.quest_ids(id).slice(2):
			_check(not rep.perk_text(id, level + 1).is_empty(), "privilégio %s %d" % [id, level + 1])
			journal._state[quest] = {"status": 3, "progress": 0, "step": 0}
			level += 1
			_check(rep.rank(id) == level and not rep.rank_name(id, level).is_empty(), "posto %s %d" % [id, level])
			if id.begins_with("court_"):
				_check(is_equal_approx(rep.discount(city), [0.05, 0.05, 0.10, 0.15][level - 3]) and rep.free_room(city) == (level >= 4), "corte %s %d" % [city, level])
			else:
				_check(rep.contract_slots(city) == [3, 4, 4, 5][level - 3] and is_equal_approx(rep.contract_bonus(city), [1.15, 1.15, 1.3, 1.5][level - 3]), "guilda %s %d" % [city, level])
		_check(level == 6 and shops.get_shop(shop).stock.size() == 2, "seis postos " + id)
	enemy.free()
	_check(saves.save_game(), "salvar reputações")
	journal.deserialize({})
	for id: String in rep.factions():
		_check(rep.rank(id) == 0 and shops.get_shop("rank_" + id).stock.is_empty(), "partida limpa " + id)
	_check(saves.load_game(), "carregar reputações")
	for id: String in rep.factions():
		_check(rep.rank(id) == 6 and shops.get_shop("rank_" + id).stock.size() == 2, "restaurou " + id)
	print("check_reputation: %d itens, %d falhas" % [unique.size(), failures])
	quit(0 if failures == 0 else 1)
