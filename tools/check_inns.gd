extends "res://tools/check_menu_v8.gd"
## Estalagens das cidades (as tavernas estão em check_homes): aluguel pelo diálogo, prazo do quarto, camas e estoque diário
## do comerciante viajante, nas cinco cidades com corte.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_inns.gd -- --save-path=<tmp>/

const CITIES := ["bastiao", "altarrubra", "porto_bruma", "solmorto", "fortefrio"]

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_inns: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	UIPauseS = load("res://scenes/ui/ui_pause.gd")
	await _new_game("knight")
	_unpause()
	for city: String in CITIES:
		await _check_keeper(city)
		await _check_real_bed(city)
		_check_trader(city)
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_inns: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(1 if _fails.size() else 0)

func _npc(id: String) -> Node:
	for n in get_nodes_in_group("npc"):
		if n.npc_id == id:
			return n
	return null

func _labels(panel: Node) -> Array:
	return panel.choices_box.get_children().map(func(b): return b.text).filter(func(s: String) -> bool: return not s.contains("Missão: "))

func _check_keeper(city: String) -> void:
	var housing := _g("Housing")
	var clock := _g("GameClock")
	var inv: Node = _player().get_node("Inventory")
	var npc := _npc("inn_keeper_" + city)
	_check(npc != null, "%s: estalajadeiro no mapa" % city)
	var lot: Dictionary = housing.inn(city)
	_check(not lot.is_empty() and lot.beds.size() >= 3, "%s: estalagem com três camas" % city)
	if npc == null or lot.is_empty():
		return
	_check(lot.rect.has_point(_g("Grid").world_to_cell(npc.global_position)), "%s: estalajadeiro na estalagem" % city)
	for bed: Vector2i in lot.beds:
		_check(housing.inn_at(bed) == city and not housing.bed_refusal(bed).is_empty(), "%s: cama %s fechada sem aluguel" % [city, bed])
	var panel: Node = _main.get_node("DialoguePanel")
	var price: int = housing.rent_price(city)
	clock.set_hour(20.0)
	inv.gold = price - 1
	npc.interact()
	await _wait(1)
	_check(panel.visible and _labels(panel).size() == 2 and "faltam 1 de ouro" in panel.lines_label.get_parsed_text(), "%s: sem ouro não aluga" % city)
	panel._close()
	inv.gold = price + 7
	npc.interact()
	await _wait(1)
	_check(_labels(panel).size() == 3 and str(price) in _labels(panel)[0], "%s: oferta com preço %s" % [city, _labels(panel)])
	panel.choices_box.get_child(0).pressed.emit()
	await _wait(1)
	_check(inv.gold == 7 and housing.has_room(city), "%s: cobra e aluga" % city)
	_check(_labels(panel).size() == 2 and "amanhã" in panel.lines_label.get_parsed_text(), "%s: informa o prazo" % city)
	panel._close()
	_check(not housing.rent(city) and inv.gold == 7, "%s: não cobra duas vezes" % city)
	for bed: Vector2i in lot.beds:
		_check(housing.bed_refusal(bed).is_empty(), "%s: cama %s liberada" % [city, bed])
	for other: String in CITIES:
		if other != city and not housing.inn(other).is_empty():
			_check(not housing.bed_refusal(housing.inn(other).beds[0]).is_empty(), "%s: aluguel não vale em %s" % [city, other])
	_check(is_equal_approx(housing.rented_left(city) / 60.0, 16.0), "%s: das 20 h ao meio-dia (%.1f h)" % [city, housing.rented_left(city) / 60.0])
	clock.advance(15.9)
	_check(housing.has_room(city), "%s: vale até o meio-dia" % city)
	clock.advance(0.2)
	_check(not housing.has_room(city) and not housing.bed_refusal(lot.beds[0]).is_empty(), "%s: vence ao meio-dia" % city)

## O caminho do jogador: aluga, vai à cama do mapa, dorme e acorda descansado.
func _check_real_bed(city: String) -> void:
	var housing := _g("Housing")
	var clock := _g("GameClock")
	var player := _player()
	var stats: Node = player.get_node("Stats")
	var lot: Dictionary = housing.inn(city)
	clock.advance(24.0)
	clock.set_hour(21.0)
	for bed: Vector2i in lot.beds:
		player._mover.teleport(_g("Grid").cell_to_world(_g("Grid").nearest_free(bed + Vector2i(0, 1), player, 3)))
		await _wait(12)
		var near := get_nodes_in_group("interactable").filter(func(n):
			return n is Node2D and n.has_method("get_interact_label") and "Dormir" in n.get_interact_label() \
				and n.global_position.distance_to(player.global_position) < 80.0)
		_check(near.size() >= 1, "%s: cama %s oferece dormir" % [city, bed])
	var bed: Vector2i = lot.beds[0]
	var bed_script: Script = load("res://scripts/world/bed.gd")
	_check(not bed_script.try_sleep(self, bed, true) and clock.period() == "noite", "%s: sem quarto não dorme" % city)
	player.get_node("Inventory").gold = housing.rent_price(city)
	_check(housing.rent(city), "%s: aluga de novo" % city)
	stats.hp = 1
	_check(bed_script.try_sleep(self, bed, true), "%s: dorme no quarto alugado" % city)
	await _wait(2)
	_check(clock.clock_text().begins_with("06:0") and clock.is_rested() and stats.hp == stats.max_hp, "%s: acorda às 6, descansado e curado (%s)" % [city, clock.clock_text()])

func _check_trader(city: String) -> void:
	var id := "inn_trader_" + city
	var shops := _g("ShopDB")
	var items := _g("ItemDB")
	var clock := _g("GameClock")
	var npc := _npc(id)
	_check(npc != null and _g("DialogueDB").has_dialogue(id) and shops.has_shop(id), "%s: comerciante viajante" % city)
	var local := {}
	for service in ["armas", "pocoes", "armaduras", "magia"]:
		var shop := "market_%s_%s" % [service, city]
		# Nem toda cidade tem os quatro ofícios no mercado.
		if not shops.has_shop(shop):
			continue
		for e in shops.get_shop(shop).stock:
			local[e.item_id] = true
	var seen := {}
	for d in 6:
		var stock: Array = shops.get_shop(id).stock
		_check(stock == shops.get_shop(id).stock, "%s: estoque estável no dia" % city)
		_check(stock.size() >= 8, "%s: estoque com %d itens" % [city, stock.size()])
		for e: Dictionary in stock:
			var item: String = e.item_id
			_check(items.has_item(item) and not local.has(item), "%s: %s vem de fora" % [city, item])
			_check(shops.sells(item, id), "%s: %s respeita a raridade da loja" % [city, item])
			_check(int(e.price) > int(items.get_item(item).value) * 0.5, "%s: %s não dá lucro na revenda" % [city, item])
		seen[str(stock)] = true
		clock.advance(24.0)
	_check(seen.size() >= 5, "%s: estoque muda com o dia (%d de 6)" % [city, seen.size()])
