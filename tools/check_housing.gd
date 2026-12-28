extends "res://tools/check_menu_v8.gd"
## Casas próprias: compra com quem governa a cidade, carpintaria, modo de
## decorar (mouse, teclado e controle), regras de espaço, guardar, expor,
## dormir, save e troca de mapa.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_housing.gd -- --save-path=<tmp>/ [--shots=<pasta>]
##
## Com janela e `--shots`, salva as telas. Sem data/house_furniture.json, ou
## com `--synthetic`, usa lotes sintéticos em terreno livre perto de cada
## cidade.

const CITIES := ["bastiao", "altarrubra", "porto_bruma", "solmorto", "fortefrio"]
var _h: Node
var _grid: Node
var _art: Script
var _panel: Node
var _shop: Node
var _decor: Node
var _display: Node
var _synthetic := false

func _run() -> void:
	var saves := _g("SaveSystem")
	if saves.is_default_path():
		printerr("check_housing: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_shots)
	UIPauseS = load("res://scenes/ui/ui_pause.gd")
	_art = load("res://scripts/world/furniture_art.gd")
	_h = _g("Housing")
	_grid = _g("Grid")
	await _new_game("knight")
	# Altarrubra começa sem rainha (ver check_regencia.gd); aqui Dahlia já reina.
	_g("Story").legacy_crown = true
	_g("Story").touch(true)
	await _wait(3)
	_bind()
	_make_lots()
	for city: String in CITIES:
		await _check_purchase(city)
		_check_carpentry(city)
	await _check_lots()
	await _check_shop()
	_check_rules()
	_check_storage()
	_check_display()
	await _check_uses()
	await _check_bed_and_light()
	await _check_tall()
	await _check_decor()
	_check_speed()
	await _check_quests_and_legendary()
	await _check_save()
	await _check_maps()
	_check_tolerance()
	await _take_shots()
	saves.delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_housing: %d ok, %d falha(s)%s" % [_oks, _fails.size(), " (lotes sintéticos)" if _synthetic else ""])
	quit(1 if _fails.size() else 0)

# --- util ----------------------------------------------------------------------

func _bind() -> void:
	_panel = _main.get_node("DialoguePanel")
	_shop = _main.get_node("ShopPanel")
	_decor = get_first_node_in_group("house_decor")
	_display = get_first_node_in_group("house_display")

func _homes() -> Node:
	return get_first_node_in_group("house_world")

func _inv() -> Node:
	return _player().get_node("Inventory")

func _npc(id: String) -> Node2D:
	for n in get_nodes_in_group("npc"):
		if n.npc_id == id:
			return n
	return null

func _labels() -> Array:
	return _panel.choices_box.get_children().map(func(b): return b.text).filter(func(s: String) -> bool: return not s.contains("Missão: "))

func _text() -> String:
	return _panel.lines_label.get_parsed_text()

func _press(part: String) -> void:
	for b in _panel.choices_box.get_children():
		if part in b.text:
			b.pressed.emit()
			return
	_check(false, "opção '%s' em %s" % [part, _labels()])

func _stand(cell: Vector2i) -> void:
	_player().global_position = _grid.cell_to_world(cell)
	_player().grid_sync()

func _empty_bag() -> void:
	for i in _inv().slots.size():
		_inv().slots[i] = {}
	_inv().changed.emit()

func _give(id: String, count := 1) -> void:
	_check(_inv().add_item(id, count) == 0, "coube %s" % id)

func _item(kind: String, city := "bastiao") -> String:
	return "furn_%s_%s" % [kind, city]

func _interior(city := "bastiao") -> Rect2i:
	return _h.house(city).interior

func _put(kind: String, offset: Vector2i, facing := "s", city := "bastiao") -> Dictionary:
	_give(_item(kind, city))
	var problem: String = _h.place(city, _item(kind, city), _interior(city).position + offset, facing)
	_check(problem.is_empty(), "%s em %s: %s" % [kind, offset, problem])
	return _h.pieces(city)[-1] if problem.is_empty() else {}

func _clear_house(city := "bastiao") -> void:
	for piece: Dictionary in _h.pieces(city).duplicate():
		_empty_bag()
		var problem: String = _h.pick_up(city, piece)
		_check(problem.is_empty(), "recolhe %s: %s" % [piece.kind, problem])
	_empty_bag()

func _complete(quest: String) -> void:
	var log := _g("QuestLog")
	log._state[quest] = {"status": log.Status.COMPLETED, "progress": 1}

func _make_lots() -> void:
	if not _h.house("bastiao").is_empty() and "--synthetic" not in OS.get_cmdline_user_args():
		return
	_synthetic = true
	var houses := {}
	for city: String in CITIES:
		var from: Vector2i = _grid.world_to_cell(_npc("court_" + city).global_position)
		for i in 1600:
			var at := from + Vector2i(i % 40 - 20, floori(i / 40.0) + 8) * Vector2i(4, 3)
			if _is_field(Rect2i(at, Vector2i(9, 9))):
				var p := at + Vector2i(1, 1)
				houses[city] = {"interior": [p.x, p.y, 6, 5], "door": [p.x + 2, p.y + 5], "sign": [p.x + 4, p.y + 6]}
				break
	_check(houses.size() == 5, "lotes sintéticos")
	_h._lots = {"houses": houses}
	_h.changed.emit("")

func _is_field(rect: Rect2i) -> bool:
	return _h._cells(rect).all(func(c): return _grid.is_walkable(c))

# --- compra ----------------------------------------------------------------------

func _check_purchase(city: String) -> void:
	var npc := _npc("court_" + city)
	var price: int = _h.price(city)
	var deed: Script = load("res://scripts/world/house_deed.gd")
	var money: String = deed.money(price)
	var offer := "Comprar a casa · %s de ouro" % money
	_empty_bag()
	_inv().gold = price + 5
	npc.interact()
	_check("Aceitar missão" in _labels()[0] and _labels().any(func(t): return offer in t), "%s: missão antes da compra: %s" % [city, _labels()])
	_check(money in deed.sign_text(city) and _g("QuestDB").get_quest("court_%s_2" % city).name in deed.sign_text(city), "%s: placa com preço e exigências" % city)
	_press(offer)
	_check("Antes, conclua" in _text() and _g("QuestDB").get_quest("court_%s_1" % city).name in _text(), "%s: diz as missões que faltam" % city)
	_check(not _labels().any(func(t): return "Assinar" in t) and not _h.buy(city), "%s: sem missões não compra" % city)
	_press("Voltar")
	_check("Aceitar missão" in _labels()[0], "%s: volta à conversa" % city)
	_complete("court_%s_1" % city)
	npc.interact()
	_press(offer)
	_check(_g("QuestDB").get_quest("court_%s_1" % city).name not in _text() and _g("QuestDB").get_quest("court_%s_2" % city).name in _text(), "%s: só a segunda missão falta" % city)
	_complete("court_%s_2" % city)
	_check("Escritura com" in deed.sign_text(city), "%s: placa liberada" % city)
	_inv().gold = price - 1
	npc.interact()
	_check(_labels().size() == 2, "%s: agradecimento mantém a oferta: %s" % [city, _labels()])
	_press(offer)
	_check("Faltam 1 de ouro" in _text() and not _labels().any(func(t): return "Assinar" in t), "%s: diz quanto falta" % city)
	_inv().gold = price + 5
	npc.interact()
	_press(offer)
	_check(not _h.owns(city) and _inv().gold == price + 5, "%s: a oferta não cobra sem confirmar" % city)
	_check("passos" in _text(), "%s: diz onde fica" % city)
	if city == "bastiao":
		await _shot("compra")
	_press("Assinar a escritura por %s de ouro" % money)
	_check(_h.owns(city) and _inv().gold == 5, "%s: comprada" % city)
	_check("carpintaria" in _text() and not _labels().any(func(t): return "Assinar" in t), "%s: orienta o dono" % city)
	_check("Dono" in deed.sign_text(city), "%s: placa com dono: %s" % [city, deed.sign_text(city)])
	npc.interact()
	_check(_labels().any(func(t): return "minha casa" in t) and not _h.buy(city), "%s: não vende duas vezes" % city)
	_panel._close()

func _check_carpentry(city: String) -> void:
	var id := "market_carpintaria_" + city
	var shop: Dictionary = _g("ShopDB").get_shop(id)
	var items := _g("ItemDB")
	var sold: Array = items.all_ids().filter(func(i): return items.get_item(i).get("type") == "furniture" and items.get_item(i).style == city)
	_check(sold.size() >= 15 and shop.stock.map(func(e): return e.item_id) == sold, "%s: carpintaria vende o estilo inteiro (%d)" % [city, sold.size()])
	_check(shop.stock.all(func(e): return int(e.price) == int(items.get_item(e.item_id).value)) and shop.sell_price_ratio == 0.5, "%s: preço e revenda" % city)
	_check(shop.stock.all(func(e): return _art.kinds().has(items.get_item(e.item_id).kind)), "%s: tudo tem desenho" % city)
	var talk: Dictionary = _g("DialogueDB").get_dialogue(id)
	_check(talk.lines.size() == 2 and talk.choices[0].shop_id == id, "%s: conversa do carpinteiro" % city)
	if not _synthetic:
		_check(_npc(id) != null, "%s: carpinteiro no mapa" % city)

func _check_lots() -> void:
	for city: String in CITIES:
		var lot: Dictionary = _h.house(city)
		var entry: Vector2i = _h._entry(lot)
		var home: Rect2i = lot.interior
		_check(_is_field(home), "%s: interior livre" % city)
		_check(_grid.is_walkable(lot.door) and _grid.cell_distance(lot.door, entry) == 1, "%s: porta ligada ao piso" % city)
		var from: Vector2i = _grid.nearest_free(_grid.world_to_cell(_npc("court_" + city).global_position) + Vector2i(0, 2))
		var path: Array = _grid.find_path(from, home.position, null, true)
		_check(not path.is_empty() and path[-1] == home.position, "%s: da corte até o canto da casa a pé" % city)
		var bed := _put("bed", Vector2i.ZERO, "s", city)
		_check(not _grid.is_walkable(home.position) and _homes().piece_node(bed) != null, "%s: cama no mapa" % city)
		_clear_house(city)
		_check(_is_field(home), "%s: piso livre outra vez" % city)

func _check_shop() -> void:
	_empty_bag()
	_inv().gold = 5000
	_g("EventBus").shop_requested.emit("market_carpintaria_bastiao")
	await _wait(3)
	var row: Node = _shop.buy_list.get_child(0)
	_check(row.get_child(0).texture != null, "loja: ícone do móvel")
	_check("×" in row.get_child(1).get_child(1).text, "loja: tamanho e função: %s" % row.get_child(1).get_child(1).text)
	_shop._on_buy_pressed(_item("bed"), int(_g("ItemDB").get_item(_item("bed")).value))
	await _wait(2)
	_check(_inv().has_item(_item("bed")), "loja: comprou a cama")
	_shop._on_item_hovered(_item("wardrobe"))
	_check("modo de decorar" in _shop.details.get_text() and "20 pilhas" in _shop.details.get_text(), "loja: detalhes")
	await _shot("loja")
	var gold: int = _inv().gold
	for b in _shop.sell_list.find_children("*", "Button", true, false):
		if b.get_meta("focus_key", "") == "sell:" + _item("bed"):
			b.pressed.emit()
			break
	_check(_inv().gold - gold == roundi(int(_g("ItemDB").get_item(_item("bed")).value) * 0.5), "loja: revende por metade")
	_shop._close()
	# Na mochila.
	_give(_item("chest"))
	_menu().open_tab("inventory")
	await _wait(3)
	var inv_panel := _inv_panel()
	var first: Button = inv_panel._list.get_child(0)
	first.grab_focus()
	await _wait(1)
	_check(inv_panel._use_btn.text == "Colocar" and not inv_panel._use_btn.disabled, "mochila: botão Colocar")
	_check("guarda 12" in inv_panel.item_summary(_item("chest")).text, "mochila: resumo do baú")
	_stand(_grid.world_to_cell(_npc("court_bastiao").global_position) + Vector2i(0, 3))
	inv_panel.use_selected()
	_check(not _decor.visible and _menu().is_open(), "mochila: fora de casa não coloca")
	_stand(_interior().position)
	inv_panel.use_selected()
	await _wait(2)
	_check(_decor.visible and not _menu().is_open() and _decor.held.get("item", "") == _item("chest"), "mochila: Colocar abre a decoração com o móvel na mão")
	_decor.release_held()
	_decor.close()
	_check(not paused, "decoração solta a pausa")
	_empty_bag()

# --- regras ----------------------------------------------------------------------

func _check_rules() -> void:
	var home := _interior()
	var o := home.position
	var entry: Vector2i = _h._entry(_h.house("bastiao"))
	_stand(o + Vector2i(5, 4))
	_check(_h.place_refusal("bastiao", "table", o - Vector2i(1, 0), "s") == "Não cabe aqui.", "parede recusa")
	_check(_h.place_refusal("bastiao", "bed", o + Vector2i(0, 4), "s") == "Não cabe aqui.", "cama não atravessa a parede")
	for kind in ["table", "chair"]:
		_check(_h.place_refusal("bastiao", kind, entry, "s") == "Bloqueia a porta.", "%s na porta recusado" % kind)
	_check(_h.place_refusal("bastiao", "rug", entry - Vector2i(0, 1), "s").is_empty(), "tapete na porta aceito")
	_check(_h.place_refusal("bastiao", "table", o + Vector2i(5, 4), "s") == _h.IN_THE_WAY, "não coloca em cima do jogador")
	_check(_h.place("bastiao", _item("table"), o, "s") == "Você não tem este móvel.", "sem o item não coloca")
	var table := _put("table", Vector2i(0, 0))
	_check(not _inv().has_item(_item("table")), "o item sai da mochila")
	_check(_h.place_refusal("bastiao", "chair", o, "s") == "Já há um móvel aqui.", "sobreposição recusada")
	_check(_h.place_refusal("bastiao", "rug", o, "s").is_empty(), "tapete por baixo da mesa")
	_check(not _grid.is_walkable(o) and not _grid.find_path(o + Vector2i(1, 0), o, null, true).has(o), "mesa bloqueia a grade e o A*")
	# Canto fechado: mesa em (1,1) e (2,0) isolariam (1,0).
	var second := _put("table", Vector2i(2, 0))
	_check(_h.place_refusal("bastiao", "table", o + Vector2i(1, 1), "s").begins_with("Fecha a passagem"), "não isola piso")
	_check(_h.place_refusal("bastiao", "chair", o + Vector2i(1, 1), "s").is_empty(), "cadeira não fecha passagem")
	# Mover e girar.
	_check(_h.move("bastiao", second, o + Vector2i(0, 0), "s") == "Já há um móvel aqui.", "mover sobre outro recusa")
	_check(_h.move("bastiao", second, o + Vector2i(3, 0), "s").is_empty() and _grid.is_walkable(o + Vector2i(2, 0)) and not _grid.is_walkable(o + Vector2i(3, 0)), "mover libera e ocupa")
	var bed := _put("bed", Vector2i(0, 1))
	_check(_h.rect_of(bed).size == Vector2i(1, 2) and _art.size("bed", "e") == Vector2i(2, 1), "girar troca largura e altura")
	_check(_h.move("bastiao", bed, o + Vector2i(0, 1), "e").is_empty(), "gira no lugar")
	_check(_grid.is_walkable(o + Vector2i(0, 2)) and not _grid.is_walkable(o + Vector2i(1, 1)), "colisão acompanha o giro")
	var node: Node2D = _homes().piece_node(bed)
	_check(is_equal_approx(node.position.y, (o.y + 2) * 32 - 1) and node.get_child(0).shape.size == Vector2(60, 28), "nó ordenado pela base")
	# Recolher.
	_inv().add_item("rusty_sword", _inv().slots.size() * 2)
	_check(_h.pick_up("bastiao", table).begins_with("Falta espaço") and _h.pieces("bastiao").has(table), "mochila cheia recusa recolher")
	_empty_bag()
	_check(_h.pick_up("bastiao", table).is_empty() and _inv().has_item(_item("table")) and _grid.is_walkable(o), "recolher devolve o item e o piso")
	_check(_h.pick_up("bastiao", table) != "" and _inv().count_item(_item("table")) == 1, "recolher duas vezes não duplica")
	_clear_house()
	_check(_is_field(home), "casa vazia")

func _check_storage() -> void:
	_empty_bag()
	var chest := _put("chest", Vector2i(0, 0))
	var wardrobe := _put("wardrobe", Vector2i(2, 0))
	_give("rusty_sword", 13)
	_give("health_potion", 5)
	_give("relic_bastiao")
	_check(_h.store("bastiao", chest, "relic_bastiao") != "" and _h.store("bastiao", chest, "gold_coin") != "", "missão e moeda não entram")
	_check(_h.store("bastiao", chest, "rusty_sword", 12).is_empty() and _h.used_slots(chest) == 12, "baú cheio com 12 pilhas")
	_check(_h.store("bastiao", chest, "rusty_sword") != "" and _inv().count_item("rusty_sword") == 1 and chest.items.rusty_sword == 12, "13ª recusada sem perder")
	_check(_h.store("bastiao", wardrobe, "health_potion", 5).is_empty() and not chest.items.has("health_potion"), "cada móvel tem o próprio conteúdo")
	_check(_h.take("bastiao", wardrobe, "health_potion", 2).is_empty() and wardrobe.items.health_potion == 3 and _inv().count_item("health_potion") == 2, "retira parte")
	_check(_h.take("bastiao", wardrobe, "health_potion", 9) != "", "não retira o que não há")
	_empty_bag()
	_give("rusty_sword", _inv().slots.size() - 12)
	_check(_h.pick_up("bastiao", chest).begins_with("Falta espaço") and chest.items.rusty_sword == 12, "baú com itens só sai se tudo couber")
	_check(_h.take("bastiao", chest, "rusty_sword", 13) != "", "limite do estoque")
	_empty_bag()
	_check(_h.pick_up("bastiao", chest).is_empty() and _inv().count_item("rusty_sword") == 12 and _inv().has_item(_item("chest")), "recolhe com o conteúdo")
	_clear_house()

func _check_display() -> void:
	_empty_bag()
	var rack := _put("weapon_rack", Vector2i(0, 0))
	var stand := _put("armor_stand", Vector2i(4, 0))
	var show := _put("showcase", Vector2i(0, 2))
	_give("rusty_sword")
	_give("oak_staff")
	_give("relic_bastiao")
	_give("health_potion")
	_check(_h.show_item("bastiao", rack, 0, "health_potion") != "" and _h.show_item("bastiao", stand, 0, "rusty_sword") != "", "cada espaço aceita o seu tipo")
	_check(_h.show_item("bastiao", show, 0, "relic_bastiao") != "", "relíquia de missão não vai ao mostrador")
	_check(_h.show_item("bastiao", rack, 0, "rusty_sword").is_empty() and not _inv().has_item("rusty_sword"), "expor tira da mochila")
	_check(_h.show_item("bastiao", show, 0, "health_potion").is_empty(), "mostrador aceita qualquer item")
	var node: Node = _homes().piece_node(rack)
	_check(node._shown.size() == 1 and node._shown[0].texture == load("res://assets/sprites/items/rusty_sword.png"), "o item aparece no móvel")
	var tip: Control = node._shown[0]._make_custom_tooltip("rusty_sword")
	_check(_g("ItemDB").get_item("rusty_sword").name in tip.text, "descrição ao passar o mouse")
	tip.free()
	_empty_bag()
	_give("oak_staff")
	_give("rusty_dagger" if _g("ItemDB").has_item("rusty_dagger") else "short_bow", _inv().slots.size() - 1)
	_check(_h.show_item("bastiao", rack, 0, "oak_staff").is_empty() and _inv().has_item("rusty_sword") and rack.shown[0] == "oak_staff", "troca com a mochila cheia")
	_check(_h.show_item("bastiao", rack, 0, "") != "" and rack.shown[0] == "oak_staff", "mochila cheia não deixa retirar")
	_empty_bag()
	_check(_h.show_item("bastiao", rack, 0, "").is_empty() and _inv().has_item("oak_staff") and node._shown.is_empty(), "retira do suporte")
	_clear_house()

# --- uso -------------------------------------------------------------------------

func _check_uses() -> void:
	_empty_bag()
	var o := _interior().position
	var bed := _put("bed", Vector2i(0, 0))
	var chest := _put("chest", Vector2i(2, 0))
	var show := _put("showcase", Vector2i(4, 0))
	_give("health_potion", 3)
	_check(_h.bed_refusal(bed.cell).is_empty(), "cama própria liberada")
	_stand(o + Vector2i(2, 1))
	await _wait(2)
	_check(_player().find_interactable_near(_player().global_position, -1.0) == _homes().piece_node(chest), "ao lado do baú, E usa o baú")
	_check("Abrir" in _homes().piece_node(chest)._label.text and _homes().piece_node(chest)._label.visible, "aviso no baú")
	await _key(KEY_E)
	_check(_shop.visible and "12 espaços" in _shop.gold_label.text, "E abre o baú: %s" % _shop.gold_label.text)
	_shop._all_units.button_pressed = true
	_shop._transfer("health_potion", false)
	await _wait(2)
	_check(chest.items.get("health_potion", 0) == 3 and not _inv().has_item("health_potion"), "painel guarda tudo")
	await _shot("bau")
	_shop._transfer("health_potion", true)
	await _wait(2)
	_check(_inv().count_item("health_potion") == 3 and chest.items.is_empty(), "painel retira tudo")
	_check(_inv().bank.is_empty(), "o cofre do banco não é usado")
	await _pad(JOY_BUTTON_B)
	_check(not _shop.visible and not paused, "B fecha o baú")
	_g("EventBus").bank_requested.emit()
	await _wait(2)
	_check("Banco" in _shop.shop_name_label.text and _shop.gold_label.text.begins_with("Ouro"), "banco continua normal")
	_shop._transfer("health_potion", false)
	_check(_inv().bank.get("health_potion", 0) == 1 and chest.items.is_empty(), "banco guarda no cofre")
	_shop._close()
	_inv().bank.clear()
	# Mostrador pelo controle.
	_stand(o + Vector2i(4, 1))
	await _wait(2)
	await _pad(JOY_BUTTON_A)
	await _wait(2)
	_check(_display.visible and paused, "A abre o mostrador")
	await _pad(JOY_BUTTON_A)
	await _wait(2)
	_check(show.shown[0] == "health_potion", "A expõe o primeiro item: %s" % [show.shown])
	await _pad(JOY_BUTTON_B)
	_check(not _display.visible and not paused, "B fecha o mostrador")
	_check(_g("ItemDB").get_item("health_potion").name in _homes().piece_node(show).get_interact_label(), "aviso diz o que está exposto")
	await _key(KEY_E)
	_check(_display.visible, "E abre o mostrador e não fecha em seguida")
	await _key(KEY_E)
	_check(not _display.visible, "E fecha o mostrador")
	# Cama.
	var clock := _g("GameClock")
	clock.set_hour(21.0)
	clock.last_sleep = -99999.0
	# Entre a cama e o baú: vale o móvel à frente.
	_stand(o + Vector2i(1, 0))
	_player()._facing = Vector2i.RIGHT
	_check(_player().find_interactable_near(_player().global_position, -1.0) == _homes().piece_node(chest), "virado para o baú, usa o baú")
	_player()._facing = Vector2i.LEFT
	await _wait(2)
	await _key(KEY_E)
	var limit := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < limit and (paused or not clock.is_rested()):
		await process_frame
	_check(clock.is_rested(), "E na cama dorme")
	clock.set_hour(10.0)
	_clear_house()

# --- modo de decorar ----------------------------------------------------------------

func _focus_text() -> String:
	var f := root.gui_get_focus_owner()
	return f.text if f is Button else ""

func _check_decor() -> void:
	_empty_bag()
	var o := _interior().position
	_give(_item("table"))
	_give(_item("bed"))
	_stand(o + Vector2i(5, 4))
	await _wait(2)
	_check(_homes()._prompt.visible and "E / A" in _homes()._prompt._button.text, "aviso de decorar dentro de casa")
	await _key(KEY_E)
	await _wait(2)
	_check(_decor.visible and paused and root.get_camera_2d() == _decor._camera, "E abre a decoração")
	_check(not _main.get_node("HUD").visible, "HUD escondido")
	_check(_focus_text() == "Colocar", "foco no primeiro móvel: %s" % _focus_text())
	# Teclado.
	_decor.hold_item(_item("table"))
	await _wait(1)
	_check(_decor.held.cell == o and _decor.refusal.is_empty(), "prévia nasce em lugar livre")
	await _key(KEY_RIGHT)
	await _key(KEY_D)
	await _key(KEY_S)
	_check(_decor.held.cell == o + Vector2i(2, 1), "setas e WASD movem: %s" % [_decor.held.cell - o])
	var facing: String = _decor.held.facing
	await _key(KEY_R)
	_check(_decor.held.facing != facing, "R gira")
	await _key(KEY_E)
	await _wait(2)
	_check(_h.pieces("bastiao").size() == 1 and _h.pieces("bastiao")[0].cell == o + Vector2i(2, 1) and _decor.held.is_empty(), "E coloca")
	# Controle: cama inválida, depois válida.
	_decor.hold_item(_item("bed"))
	_decor.move_to(o + Vector2i(2, 0))
	_check(_decor.refusal == "Já há um móvel aqui.", "prévia vermelha: %s" % _decor.refusal)
	await _pad(JOY_BUTTON_A)
	_check(_h.pieces("bastiao").size() == 1 and not _decor.held.is_empty(), "A não coloca em lugar inválido")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _pad(JOY_BUTTON_DPAD_LEFT)
	_check(_decor.held.cell == o, "direcional move: %s" % [_decor.held.cell - o])
	for value in [0.9, 1.0, 0.95, 0.0]:
		var ev := InputEventJoypadMotion.new()
		ev.axis = JOY_AXIS_LEFT_X
		ev.axis_value = value
		root.push_input(ev)
	_check(_decor.held.cell == o + Vector2i(1, 0), "um toque no analógico anda uma célula: %s" % [_decor.held.cell - o])
	await _pad(JOY_BUTTON_X)
	_check(_decor.held.facing != "s", "X gira")
	await _pad(JOY_BUTTON_B)
	_check(_decor.held.is_empty() and _decor.visible and _inv().has_item(_item("bed")), "B desiste sem perder o móvel")
	# Mouse: clicar na mesa pega, mover e clicar solta.
	await _wait(2)
	var table: Dictionary = _h.pieces("bastiao")[0]
	await _click_cell(o + Vector2i(2, 1))
	_check(_decor.held.has("piece") and is_same(_decor.held.piece, table), "clique pega o móvel da casa")
	await _click_cell(o + Vector2i(3, 2))
	_check(_focus_text() == "Mover", "o foco volta para o móvel: %s" % _focus_text())
	_check(table.cell == o + Vector2i(3, 2) and _decor.held.is_empty(), "clique solta no lugar novo: %s" % [table.cell - o])
	_decor.pick_up(table)
	await _wait(2)
	_check(_h.pieces("bastiao").is_empty() and _inv().has_item(_item("table")), "recolher pela lista")
	await _key(KEY_ESCAPE)
	_check(not _decor.visible and not paused and _main.get_node("HUD").visible and root.get_camera_2d() != _decor._camera, "Esc fecha e devolve câmera e HUD")
	_stand(_h.house("bastiao").door + Vector2i(0, 2))
	await _wait(2)
	_check(not _homes()._prompt._button.visible or not _homes()._prompt.visible, "fora de casa não há aviso")
	await _key(KEY_E)
	_check(not _decor.visible, "fora de casa não decora")
	_stand(_h.house("bastiao").sign + Vector2i(0, 1))
	await _wait(2)
	_check("Dono" in _homes()._prompt.sign_text(), "placa lida de perto: %s %s" % [paused, _homes()._prompt.sign_text()])
	_empty_bag()

func _click_cell(cell: Vector2i) -> void:
	var pos: Vector2 = _decor._overlay.get_canvas_transform() * _grid.cell_to_world(cell)
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev, true)
	await _wait(2)

## O ponto de dormir e a luz andam e somem junto com o móvel.
func _check_bed_and_light() -> void:
	_clear_house()
	var o := _interior().position
	_stand(o + Vector2i(1, 4))
	var lights := get_nodes_in_group("day_light").size()
	for kind in ["lamp", "fireplace"]:
		var piece := _put(kind, Vector2i(1, 0))
		var lamp: Node2D = _homes().piece_node(piece).get_node("Light")
		var glow: Dictionary = _art.light(kind, piece.style, "s")
		_check(lamp.global_position.is_equal_approx(Vector2(piece.cell * 32) + glow.pos), "%s: luz na chama" % kind)
		_check(_h.move("bastiao", piece, o + Vector2i(3, 0), "s").is_empty(), "%s muda de lugar" % kind)
		lamp = _homes().piece_node(piece).get_node("Light")
		_check(lamp.global_position.is_equal_approx(Vector2(piece.cell * 32) + glow.pos), "%s: a luz acompanha" % kind)
		_check(get_nodes_in_group("day_light").size() == lights + 1, "%s: uma luz só" % kind)
		_h.pick_up("bastiao", piece)
		await _wait(2)
		_check(get_nodes_in_group("day_light").size() == lights, "%s: a luz some ao recolher" % kind)
		_empty_bag()
	var bed := _put("bed", Vector2i(0, 0))
	var near := func(cell: Vector2i) -> String:
		_stand(cell)
		var found: Node = _player().find_interactable_near(_player().global_position, -1.0)
		return found.get_interact_label() if found else ""
	_check("Dormir" in near.call(o + Vector2i(1, 1)), "dormir ao lado da cama")
	_check(_h.move("bastiao", bed, o + Vector2i(4, 0), "s").is_empty(), "a cama muda de lugar")
	_check("Dormir" not in near.call(o + Vector2i(1, 1)) and "Dormir" in near.call(o + Vector2i(3, 1)), "o ponto de dormir acompanha")
	_h.pick_up("bastiao", bed)
	await _wait(2)
	_check("Dormir" not in near.call(o + Vector2i(3, 1)), "sem cama, sem dormir")
	_empty_bag()

## Móveis altos: o que fica atrás continua visível e clicável.
func _check_tall() -> void:
	_clear_house()
	var o := _interior().position
	var tall := _put("wardrobe", Vector2i(1, 2))
	var chest := _put("chest", Vector2i(1, 1))
	var node: Node2D = _homes().piece_node(tall)
	_stand(o + Vector2i(2, 1))
	await _wait(3)
	_check(node.modulate.a < 1.0, "armário translúcido na frente do jogador")
	await _shot("atras_do_armario")
	_stand(o + Vector2i(1, 0))
	await _wait(3)
	_check(node.modulate.a < 1.0, "armário translúcido na frente do baú em uso")
	_stand(o + Vector2i(4, 3))
	await _wait(3)
	_check(node.modulate.a == 1.0, "armário opaco longe dali")
	_stand(o + Vector2i(2, 1))
	await _wait(3)
	await _click_cell(chest.cell)
	_check(_shop.visible and "12 espaços" in _shop.gold_label.text, "clique no baú atrás do armário")
	_shop._close()
	await _wait(3)
	_h.pick_up("bastiao", tall)
	_empty_bag()
	# O item exposto sobe para a célula de trás.
	var stand := _put("showcase", Vector2i(1, 2))
	_give("health_potion")
	_h.show_item("bastiao", stand, 0, "health_potion")
	_homes().sync("bastiao")
	_stand(o + Vector2i(2, 1))
	await _wait(3)
	await _click_cell(chest.cell)
	_check(_shop.visible, "clique no baú atrás do item exposto")
	_shop._close()
	await _wait(3)
	_unpause()
	_clear_house()

func _check_speed() -> void:
	_empty_bag()
	_stand(_interior().position + Vector2i(5, 4))
	_give(_item("table"), 1)
	_grid.is_walkable(Vector2i.ZERO)
	var worst := 0.0
	var total := 0.0
	for i in 20:
		var cell := _interior().position + Vector2i(i % 5, 0)
		var t := Time.get_ticks_usec()
		var problem: String = _h.place("bastiao", _item("table"), cell, "s")
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		_check(problem.is_empty(), "medição: %s" % problem)
		worst = maxf(worst, ms)
		total += ms
		_h.pick_up("bastiao", _h.pieces("bastiao")[0])
	print("colocar um móvel: média %.2f ms, pior %.2f ms" % [total / 20, worst])
	_check(total / 20 < 5.0, "colocar um móvel em menos de 5 ms (%.2f)" % (total / 20))
	_empty_bag()

func _check_quests_and_legendary() -> void:
	var log := _g("QuestLog")
	var quests: Dictionary = _g("QuestDB")._quests if "_quests" in _g("QuestDB") else {}
	var chest := _put("chest", Vector2i(0, 0))
	var tested := false
	for id: String in quests:
		var goal: Dictionary = quests[id].get("objective", {})
		if goal.get("type") != "collect" or not _h.can_leave(goal.target) or log.get_status_string(id) != "not_started" or not log.is_available(id):
			continue
		tested = true
		log.start_quest(id)
		_give(goal.target, int(goal.count))
		await _wait(2)
		_check(log.get_status_string(id) == "completable", "coleta %s completa na mochila" % id)
		_h.store("bastiao", chest, goal.target, int(goal.count))
		await _wait(2)
		_check(log.get_status_string(id) == "active", "guardado em casa não conta para a coleta")
		_h.take("bastiao", chest, goal.target, int(goal.count))
		await _wait(2)
		_check(log.get_status_string(id) == "completable", "de volta à mochila, conta")
		_empty_bag()
		break
	print("coleta com item comum testada: %s" % tested)
	var legend: String = _g("ItemDB").legendaries()[0]
	var registry := _g("LegendaryRegistry")
	registry.mark_found(legend)
	_give(legend)
	var show := _put("showcase", Vector2i(2, 0))
	_check(_h.show_item("bastiao", show, 0, legend).is_empty(), "lendário no mostrador")
	_check(registry.is_found(legend) and legend in registry.serialize(), "lendário exposto continua único")
	registry.release(legend)
	_check(registry.is_found(legend), "lendário exposto não volta ao sorteio")
	_clear_house()

# --- persistência ----------------------------------------------------------------------

func _furnish() -> void:
	_empty_bag()
	_stand(_interior().position + Vector2i(1, 3))
	_put("rug", Vector2i(1, 1))
	_put("bed", Vector2i(0, 0))
	var chest := _put("chest", Vector2i(2, 0))
	var rack := _put("weapon_rack", Vector2i(3, 0))
	var stand := _put("armor_stand", Vector2i(5, 0))
	var show := _put("showcase", Vector2i(5, 2))
	_put("lamp", Vector2i(5, 4))
	_put("table", Vector2i(2, 2))
	_put("chair", Vector2i(3, 2), "w")
	_give("health_potion", 40)
	_h.store("bastiao", chest, "health_potion", 40)
	for pair in [[rack, 0, "rusty_sword"], [rack, 1, "oak_staff"], [show, 0, "ruby" if _g("ItemDB").has_item("ruby") else "mana_potion"]]:
		_give(pair[2])
		_h.show_item("bastiao", pair[0], pair[1], pair[2])
	var items := _g("ItemDB")
	for slot in 3:
		for id: String in items.all_ids():
			if items.get_equip(id).get("slot", "") == ["helmet", "armor", "shield"][slot]:
				_give(id)
				_h.show_item("bastiao", stand, slot, id)
				break
	_check(stand.shown.all(func(id): return not id.is_empty()), "estande completo: %s" % [stand.shown])

func _state() -> String:
	return JSON.stringify(_h.serialize())

func _check_save() -> void:
	_furnish()
	_stand(_interior().position + Vector2i(1, 3))
	var before := _state()
	var saves := _g("SaveSystem")
	_check(saves.save_game(1), "salva")
	_h.reset()
	await _wait(1)
	_check(_is_field(_interior()) and not _h.owns("bastiao"), "partida nova limpa a casa e a grade")
	_check(saves.load_game(1), "carrega")
	await _wait(4)
	_unpause()
	_bind()
	_check(_state() == before, "mobília, itens guardados e expostos voltam iguais")
	_check(_homes()._pieces.bastiao.size() == 9, "nós dos móveis recriados")
	_check(not _grid.is_walkable(_interior().position), "colisão refeita")
	# No lote sintético, em campo aberto, um inimigo pode nascer no lugar.
	_check(_synthetic or _grid.world_to_cell(_player().global_position) == _interior().position + Vector2i(1, 3), "jogador no mesmo piso: %s" % (_grid.world_to_cell(_player().global_position) - _interior().position))

func _check_maps() -> void:
	var before := _state()
	var world := _g("WorldManager")
	world.load_map_now("crypt")
	await _wait(5)
	_check(_homes() == null and _state() == before, "masmorra não mexe na casa")
	world.load_map_now("overworld")
	await _wait(5)
	_bind()
	_check(_state() == before and _homes()._pieces.bastiao.size() == 9, "de volta: mobília no lugar")
	_check(not _grid.is_walkable(_interior().position), "de volta: colisão no lugar")
	# Mudança feita com outro mapa aberto.
	world.load_map_now("crypt")
	await _wait(5)
	var bed: Dictionary = _h.pieces("bastiao")[1]
	_check(bed.kind == "bed" and _h.pick_up("bastiao", bed).is_empty(), "recolhe com o mapa fechado")
	world.load_map_now("overworld")
	await _wait(5)
	_bind()
	_check(_grid.is_walkable(_interior().position), "grade do cache corrigida na volta")

func _check_tolerance() -> void:
	var data: Dictionary = JSON.parse_string(_state())
	var list: Array = data.owned.bastiao.furniture
	list.append({"kind": "trono_antigo", "style": "bastiao", "cell": [0, 0], "facing": "s", "items": {"health_potion": 4}, "shown": []})
	list.append({"kind": "chest", "style": "bastiao", "cell": [-9000, 0], "facing": "s", "items": {"mana_potion": 7, "item_que_sumiu": 2}, "shown": []})
	var size: int = list.size()
	_inv().bank.clear()
	_h.deserialize(data)
	_h._return_lost()
	var bank: Dictionary = _inv().bank
	_check(_h.pieces("bastiao").size() == size - 2, "móveis bons continuam")
	_check(bank.get("health_potion", 0) == 4 and bank.get("mana_potion", 0) == 7 and bank.get(_item("chest"), 0) == 1, "o resto vai ao banco: %s" % [bank])
	_check(_h.serialize().lost.get("item_que_sumiu", 0) == 2 and _h.serialize().lost.has("furn_trono_antigo_bastiao"), "o que o jogo não conhece fica guardado no save")
	_h.deserialize({})
	_check(_h.owned.is_empty(), "save antigo começa sem casa")
	_h.deserialize(JSON.parse_string(JSON.stringify(data)))
	_inv().bank.clear()

# --- imagens ----------------------------------------------------------------------------

func _shot(name: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_shots, name])

func _take_shots() -> void:
	if _shots.is_empty():
		return
	var clock := _g("GameClock")
	for city: String in CITIES:
		if not _h.owns(city):
			_h.owned[city] = {"furniture": []}
	_clear_house()
	clock.set_hour(10.0)
	var o := _interior().position
	_stand(o + Vector2i(2, 3))
	await create_timer(4.0).timeout
	await _shot("casa_vazia")
	_furnish()
	_stand(o + Vector2i(2, 3))
	await _wait(20)
	await _shot("casa_mobiliada")
	_stand(_h.house("bastiao").sign + Vector2i(0, 1))
	await _wait(20)
	await _shot("placa")
	_stand(o + Vector2i(2, 3))
	for kind in ["bed_double", "plant", "bookshelf", "bench"]:
		_give(_item(kind))
	await _wait(3)
	_homes().open_decor()
	await _shot("decorando_lista")
	_decor.hold_item(_item("plant"))
	await _shot("decorando_verde")
	_decor.release_held()
	_decor.hold_item(_item("bookshelf"))
	_decor.move_to(o + Vector2i(1, 0))
	await _shot("decorando_vermelho")
	_decor.release_held()
	_decor.close()
	for piece: Dictionary in _h.pieces("bastiao"):
		if piece.kind == "armor_stand":
			_give("rusty_sword")
			_h.display_requested.emit("bastiao", piece)
			await _shot("expositor")
			_display.close()
	clock.set_hour(22.0)
	await _wait(60)
	await _shot("noite")
	clock.set_hour(10.0)
	for city: String in CITIES.slice(1):
		_empty_bag()
		o = _interior(city).position
		for spec in [["rug", 1, 1], ["bed_double", 0, 0], ["wardrobe", 2, 0], ["showcase", 4, 0], ["fireplace", 4, 2], ["table", 2, 2], ["plant", 5, 4]]:
			_put(spec[0], Vector2i(spec[1], spec[2]), "s", city)
		_give("mana_potion")
		_h.show_item(city, _h.pieces(city)[3], 0, "mana_potion")
		_stand(o + Vector2i(1, 3))
		await _wait(40)
		await _shot("casa_" + city)
