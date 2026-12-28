extends "res://tools/check_save_menu.gd"
## Godot --headless --path . --script res://tools/check_reputation.gd -- --save-path=<pasta temporária>/

func _run() -> void:
	if not _prepare():
		return
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames()
	# Altarrubra começa sem rainha (ver check_regencia.gd); aqui Dahlia já reina.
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
	inv.add_item("gold_coin", 150000)
	_check(rep.factions().size() == 10, "dez reputações")
	for id: String in rep.factions():
		var shop := "rank_" + id
		var catalog: Array = rep.stock(id)
		_check(catalog.size() == 6 and shops.get_shop(shop).stock.is_empty(), "catálogo inicial " + id)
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
			# O desconto da corte vale também aqui, no arsenal da guilda.
			price = int(rep.stock(id)[level - 1].price)
			_check(price == ceili(int(entry.price) * (1.0 - rep.discount(id.trim_prefix("court_").trim_prefix("market_guilda_"))) - 0.0001), "desconto " + item)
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
		# Postos 3 a 6: uma peça e um privilégio da cidade.
		var city := id.trim_prefix("court_").trim_prefix("market_guilda_")
		for quest: String in rep.quest_ids(id).slice(2):
			_check(not rep.perk_text(id, level + 1).is_empty(), "privilégio %s %d" % [id, level + 1])
			var locked: Dictionary = rep.stock(id)[level]
			bus.shop_requested.emit(shop)
			var row: Button = panel.buy_list.get_child(level).get_child(-1)
			_check(row.disabled and row.text == "Rank %d" % (level + 1), "bloqueado %s %d" % [id, level + 1])
			var purse: int = inv.gold
			panel._on_buy_pressed(locked.item_id, int(locked.price))
			_check(inv.gold == purse and not inv.has_item(locked.item_id), "recusou compra " + locked.item_id)
			panel._close()
			journal._state[quest] = {"status": 3, "progress": 0, "step": 0}
			level += 1
			_check(rep.rank(id) == level and not rep.rank_name(id, level).is_empty(), "posto %s %d" % [id, level])
			if id.begins_with("court_"):
				_check(is_equal_approx(rep.discount(city), [0.05, 0.05, 0.10, 0.15][level - 3]) and rep.free_room(city) == (level >= 4), "corte %s %d" % [city, level])
			else:
				_check(rep.contract_slots(city) == [3, 4, 4, 5][level - 3] and is_equal_approx(rep.contract_bonus(city), [1.15, 1.15, 1.3, 1.5][level - 3]), "guilda %s %d" % [city, level])
			_buy_piece(id, level, rep, shops, bus, panel, inv, unique)
			await process_frame
		_check(level == 6 and shops.get_shop(shop).stock.size() == 6, "seis postos " + id)
	enemy.free()
	_check(saves.save_game(), "salvar reputações")
	journal.deserialize({})
	for id: String in rep.factions():
		_check(rep.rank(id) == 0 and shops.get_shop("rank_" + id).stock.is_empty(), "partida limpa " + id)
	await _check_locked_focus(bus, panel)
	_check(saves.load_game(), "carregar reputações")
	for id: String in rep.factions():
		_check(rep.rank(id) == 6 and shops.get_shop("rank_" + id).stock.size() == 6, "restaurou " + id)
	print("check_reputation: %d itens, %d falhas" % [unique.size(), failures])
	quit(0 if failures == 0 else 1)

## A peça do posto recém-aberto: aviso de promoção, desconto da corte, preço
## igual na lista, no botão e na cobrança.
func _buy_piece(id: String, level: int, rep: Node, shops: Node, bus: Node, panel: Node, inv: Node, unique: Dictionary) -> void:
	var shop := "rank_" + id
	var city := id.trim_prefix("court_").trim_prefix("market_guilda_")
	var entry: Dictionary = rep.stock(id)[level - 1]
	var item: String = entry.item_id
	var data: Dictionary = root.get_node("ItemDB").get_item(item)
	_check(int(entry.rank) == level and not unique.has(item) and data.faction == id, "peça %s %d" % [id, level])
	unique[item] = true
	var text: String = rep.promotion_text(id, level)
	_check(text.contains(data.name) and text.contains(rep.perk_text(id, level)), "aviso de promoção %s %d" % [id, level])
	var table := int(shops._shops[shop].stock[level - 1].price)
	var price := ceili(table * (1.0 - rep.discount(city)) - 0.0001)
	_check(int(entry.price) == price and int(shops.get_shop(shop).stock[level - 1].price) == price, "preço %s: %d, esperado %d" % [item, entry.price, price])
	bus.shop_requested.emit(shop)
	var line: Node = panel.buy_list.get_child(level - 1)
	var shown := false
	for label in line.find_children("*", "Label", true, false):
		shown = shown or label.text.begins_with("%d g" % price)
	_check(panel.buy_list.get_child_count() == 6 and shown, "preço à vista " + item)
	var gold: int = inv.gold
	if price != table:
		panel._on_buy_pressed(item, price - 1)
		_check(inv.gold == gold, "recusa preço errado " + item)
	line.get_child(-1).pressed.emit()
	_check(inv.gold == gold - price and inv.has_item(item), "compra " + item)
	inv.remove_item(item, 1)
	panel._close()

## Posto zero, tudo trancado: teclado e controle chegam às seis peças, os
## detalhes acompanham, e a aba Ranks rola até o último posto.
func _check_locked_focus(bus: Node, panel: Node) -> void:
	bus.shop_requested.emit("rank_market_guilda_solmorto")
	await _wait_frames()
	_check(panel.buy_list.get_child_count() == 6, "seis trancadas à vista")
	var seen := {}
	for code: Key in [KEY_LEFT, KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_DOWN, KEY_DOWN]:
		await _key(code)
		var at := root.gui_get_focus_owner()
		if at != null and panel.buy_list.is_ancestor_of(at):
			seen[at.item_id] = true
			_check(at.disabled and panel.details._item_id == at.item_id, "detalhes de " + at.item_id)
	_check(seen.size() == 6, "foco nas seis trancadas: %s" % [seen.keys()])
	panel._close()
	await _wait_frames()
	# As missões dadas como feitas deixaram pistas na fila.
	root.get_node("Story")._notes.clear()
	var note := current_scene.get_node("DialoguePanel")
	if note.visible:
		note._close()
		await _wait_frames()
	var menu := get_first_node_in_group("character_menu")
	menu.open_tab("ranks")
	await _wait_frames(8)
	var tab := menu.find_child("RanksTab", true, false)
	await _key(KEY_RIGHT)
	for i in 3:
		await _key(KEY_DOWN)
	var card := root.gui_get_focus_owner()
	_check(card is PanelContainer and tab._scroll.get_global_rect().encloses(card.get_global_rect().grow(-8)), "foco no último posto, inteiro na tela")
	for id: String in tab._buttons:
		tab._show_faction(id)
		await _wait_frames(2)
		var grid: Node = tab._details.find_children("*", "GridContainer", true, false)[0]
		_check(grid.get_child_count() == 6, "seis cartões " + id)
		_check(tab._details.size.x <= tab._scroll.size.x + 1.0, "aba cabe na largura " + id)
	menu.close()
	await _wait_frames()
