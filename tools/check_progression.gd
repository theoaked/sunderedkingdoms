extends "res://tools/check_menu_v8.gd"
## Godot --headless --path . --script res://tools/check_progression.gd -- --save-path=<pasta temporária>/

func _run() -> void:
	var saves := _g("SaveSystem")
	if saves.is_default_path():
		printerr("Informe --save-path em uma pasta temporária.")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
	await _new_game("knight")
	var inv := _player().get_node("Inventory")
	var log := _g("QuestLog")
	var reg := _g("LegendaryRegistry")
	var herb := _main.get_node("World/HerbPickup1")
	_check(not herb.visible and not herb.monitoring, "erva oculta antes do aceite")
	herb._on_body_entered(_player())
	_check(not inv.has_item("healing_herb"), "sem coleta antecipada no chão")
	_check_herb_drops(false)
	inv.add_item("healing_herb", 3)
	_check(saves.save_game() and saves.load_game(), "save com ervas antes do aceite")
	await _wait(3)
	inv = _player().get_node("Inventory")
	herb = _main.get_node("World/HerbPickup1")
	_check(not inv.has_item("healing_herb") and inv.bank.get("healing_herb") == 3, "ervas antigas preservadas no banco")
	_check(log.start_quest("herbal_remedy") and herb.visible, "erva aparece ao aceitar")
	_check_herb_drops(true)
	_check(inv.withdraw("healing_herb", 3), "resgata ervas antigas")
	herb._on_body_entered(_player())
	_check(log.get_progress("herbal_remedy") == 4, "conta ervas do chão e do banco")
	log.deserialize(log.serialize())
	_check(inv.count_item("healing_herb") == 4 and not herb.visible, "mantém progresso e tempo de reaparecimento")
	var corpse = load("res://scenes/combat/corpse.tscn").instantiate()
	corpse.mob_id = "slime"
	corpse.loot = [{"item_id":"healing_herb","count":1},{"item_id":"bone","count":1}]
	_main.get_node("World").add_child(corpse)
	_check(corpse.loot.size() == 2, "erva disponível no corpo durante a coleta")
	inv.add_item("healing_herb", 3)
	await _wait(2)
	_check(corpse.loot.size() == 1 and corpse.loot[0].item_id == "bone", "sem erva em corpo anterior à meta")
	_check(not _main.get_node("World/HerbPickup2").visible, "sem novas ervas com a meta atingida")
	_check_herb_drops(false)
	_check(log.complete_quest("herbal_remedy"), "entrega com excedente")
	var other := _main.get_node("World/HerbPickup2")
	other._respawn()
	_check(not other.visible and not inv.has_item("healing_herb"), "sem sobras ou respawn")
	_check(corpse.loot.size() == 1 and corpse.loot[0].item_id == "bone", "limpa apenas a erva no corpo antigo")
	_check_herb_drops(false)
	# Simula um save antigo com ervas sobrando.
	inv.add_item("healing_herb", 3)
	_check(saves.save_game() and saves.load_game(), "carrega partida antiga")
	await _wait(3)
	_check(not inv.has_item("healing_herb") and not _main.get_node("World/HerbPickup1").visible, "limpeza após carregar")
	inv.deserialize({"bag_upgrades":4,"slots":[{"index":59,"item_id":"oak_staff","count":1}]})
	_check(inv.slots.size()==60 and inv.slots[59].item_id=="oak_staff" and inv.expansion_price()==12000, "save antigo com quatro compras")
	inv.deserialize({})
	_check(inv.slots.size() == 20 and not inv.expand_bag(), "sem ouro mantém capacidade inicial")
	inv.add_item("legend_thornfang", 1)
	_menu().open_tab("inventory")
	await _wait(4)
	_check(_inv_panel().find_child("ExpandBag",true,false) == null, "sem compra no inventário")
	_menu().close()
	var dialog := _main.get_node("DialoguePanel")
	var master := _main.get_node("World/NPC_market_couro_duna")
	_check(not log.start_quest("crow_satchel"), "missão bloqueada antes dos 80")
	master.interact(_player())
	_check(not dialog.choices_box.get_children().any(func(b: Button) -> bool: return b.text.contains("Ampliar")), "sem compra quando falta ouro")
	dialog._close()
	inv.add_item("gold_coin", 45000)
	for i in 6:
		# Fortefrio, Bastião e depois Duna: as compras somam entre oficinas.
		var artisan := master if i >= 2 else _main.get_node("World/NPC_market_couro_" + ["fortefrio", "bastiao"][i])
		if i < 3:
			_player().global_position = artisan.global_position + Vector2(0,32)
			_player().grid_sync()
			root.get_camera_2d().reset_smoothing()
			await _wait(4)
			_check(_player().find_interactable_near(_player().global_position,-1) == artisan, "interação na oficina")
		artisan.interact(_player())
		await _wait(3)
		if i == 0:
			await _shot("coureiro.png")
		await _pad(JOY_BUTTON_A)
		_check(inv.slots.size() == 20 + i*10, "confirmação antes de cobrar")
		await _pad(JOY_BUTTON_A)
		await _wait(2)
		_check(inv.slots.size() == 30 + i*10, "reforço de dez espaços")
		dialog._close()
	_check(inv.slots.size() == 80 and inv.gold == 2000 and not inv.expand_bag(), "limite de compras")
	var boss = load("res://scripts/enemies/enemy.gd").new()
	boss.enemy_id = "barao_corvo"
	_check(not _has_bag(boss.roll_loot()), "bolsa não cai antes do contrato")
	master.interact(_player())
	await _wait(3)
	await _shot("bolsa.png")
	dialog.choices_box.get_child(0).pressed.emit()
	_check(log.get_status_string("crow_satchel") == "active" and _has_bag(boss.roll_loot()), "bolsa garantida no chefe")
	var locator = load("res://scenes/ui/quest_target.gd")
	var target: Dictionary = locator.find_target(self, "crow_satchel", _player().global_position)
	_check(target.get("kind") == "exit" and target.node.target_map == "dg_forte", "marcador do forte")
	inv.add_item("folded_satchel",1)
	_check(inv.deposit("folded_satchel") and log.get_status_string("crow_satchel") == "active", "bolsa guardada no banco")
	inv.add_item("folded_satchel",1)
	_check(locator.find_target(self, "crow_satchel", _player().global_position).get("node") == master, "volta a Baltar")
	master.interact(_player())
	dialog.choices_box.get_child(0).pressed.emit()
	dialog._close()
	_check(not inv.has_item("folded_satchel") and not inv.bank.has("folded_satchel") and inv.slots.size()==100 and not inv.expand_bag(), "entrega dá vinte espaços")
	_check(not log.complete_quest("crow_satchel") and not _has_bag(boss.roll_loot()), "sem duplicação")
	boss.free()
	_check(inv.add_item("iron_sword", 99) == 0 and inv.slots[99].item_id == "iron_sword", "último espaço utilizável")
	var chest := _main.get_node("World/ow_valgelo")
	_check(chest.open().is_empty() and not chest.is_opened() and inv.gold == 2000, "mochila cheia mantém tesouro intacto")
	_check(inv.take_from_slot(99), "libera um espaço extra")
	var items: Array = chest.open()
	var found := reg.found_ids() as Array
	_check(items.size() == 2 and found.is_empty(), "Valgelo começa no nível 58: baú sem lendário")
	_check(chest.open().is_empty(), "baú único")
	_check(saves.save_game() and saves.load_game(), "salva e carrega mochila e baú")
	await _wait(4)
	_check(inv.slots.size() == 100 and inv.slots[99].has("item_id"), "capacidade e último slot preservados")
	_check(_main.get_node("World/ow_valgelo").is_opened() and reg.found_ids() == found, "tesouro não se repete após carregar")
	for id in ["ow_meteoro", "ow_nucleo"]:
		# Os tesouros incluem os equipamentos regionais e um lendário.
		var needed: int = _g("WorldManager").get_chest(id).items.size() + 1
		inv.remove_item("iron_sword", needed)
		_check(not _main.get_node("World/" + id).open().is_empty(), "espaço para " + id)
	_check(reg.found_ids().size() == 2, "dois baús dão lendários distintos")
	inv.remove_item("iron_sword", 1)
	var before: int = inv.gold
	_g("EventBus").shop_requested.emit("altarrubra_forja")
	await _wait(3)
	var shop := _main.get_node("ShopPanel")
	for button_node in shop.buy_list.find_children("*", "ItemButton", true, false):
		if button_node.item_id == "altar_blade":
			button_node.grab_focus()
			await _shot("loja.png")
			await _pad(JOY_BUTTON_A)
			break
	_check(inv.has_item("altar_blade") and inv.gold == before - 1695, "compra rara na forja pelo controle")
	shop._close()
	inv.deserialize({})
	for id in ["iron_sword","oak_staff","iron_sword","leather_armor","ring_elm","health_potion","health_potion"]:
		inv.add_item(id,1)
	_g("EventBus").shop_requested.emit("altarrubra_forja")
	await _wait(3)
	for mode in 4:
		shop._sort_sell.select(mode)
		shop._sort_sell.item_selected.emit(mode)
		await _wait(3)
		var ids := _sale_ids(shop)
		var copy := ids.duplicate()
		copy.sort_custom(func(a,b): return _g("ItemDB").sort_before(a,b,shop.SELL_ORDER[mode]))
		_check(ids == copy, "ordenação %d" % mode)
		var victim := "iron_sword" if mode % 2 == 0 else "health_potion"
		var sale: Button = shop.sell_list.get_child(ids.find(victim)).get_child(-1)
		sale.grab_focus()
		sale.pressed.emit()
		await _wait(4)
		if mode >= 2:
			ids.erase(victim)
		_check(ids == _sale_ids(shop) and shop._sort_sell.selected == mode, "ordem após venda %d" % mode)
		var focus: String = root.gui_get_focus_owner().get_meta("focus_key","")
		_check(focus == "sell:" + victim if mode < 2 else focus.begins_with("sell:"), "foco mantido após venda")
	shop._close()
	_main.queue_free()
	await _wait(4)
	print("check_progression: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _check_herb_drops(expected: bool) -> void:
	var enemy = load("res://scripts/enemies/enemy.gd").new()
	for mob in ["slime", "blighted_treant"]:
		enemy.enemy_id = mob
		var dropped := false
		for i in 100:
			for entry in enemy.roll_loot():
				dropped = dropped or entry.item_id == "healing_herb"
		_check(dropped == expected, "erva em %s no estado %s" % [mob, _g("QuestLog").get_status_string("herbal_remedy")])
	enemy.free()

func _sale_ids(shop: Node) -> Array:
	var ids := []
	for row in shop.sell_list.get_children():
		ids.append(row.get_child(-1).item_id)
	return ids

func _has_bag(items: Array) -> bool:
	for entry in items:
		if entry.item_id == "folded_satchel":
			return true
	return false
