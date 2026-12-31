extends "res://tools/check_menu_v8.gd"
## Tavernas, cocheiros, residência, Retorno e ícones do mapa:
## uma taverna alcançável com camas e um cocheiro em cada cidade e vila; a
## residência trocada na conversa; o Retorno por tecla, controle e clique,
## o que o interrompe, a recarga e o save; e o que aparece nos mapas.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_homes.gd -- --save-path=<tmp>/ [--shots=<pasta>]

const SETTLEMENTS := 22
var Travel: GDScript
var Icons: GDScript
var Pin: GDScript
var RecallS: GDScript
var housing: Node
var grid: Node
var recall: Node
var layout: Dictionary
var shots := ""

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_homes: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	UIPauseS = load("res://scenes/ui/ui_pause.gd")
	Travel = load("res://scripts/world/travel.gd")
	Icons = load("res://scenes/ui/map_icons.gd")
	Pin = load("res://scripts/world/map_pin.gd")
	RecallS = load("res://scripts/world/recall.gd")
	housing = _g("Housing")
	grid = _g("Grid")
	layout = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	await _new_game("knight")
	_unpause()
	recall = _player().get_node("Recall")
	_player().get_node("Stats").invulnerable = true
	if not shots.is_empty():
		await _take_shots()
	else:
		_check_taverns()
		await _check_home()
		await _check_recall()
		await _check_dungeon_recall()
		await _check_save()
		await _check_travel()
		await _check_icons()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_homes: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(1 if _fails.size() else 0)

func _npc(id: String) -> Node:
	for n in get_nodes_in_group("npc"):
		if n.npc_id == id:
			return n
	return null

func _places() -> Array:
	return layout.settlements.filter(func(s: Dictionary) -> bool: return s.type != "ruin")

func _jump(cell: Vector2i) -> void:
	_player()._mover.teleport(grid.cell_to_world(grid.nearest_free(cell, _player(), 4)))
	_player().get_node("Camera2D").reset_smoothing()

## Células alcançadas a pé a partir da praça do Bastião.
func _flood() -> Dictionary:
	var rect: Rect2i = grid.get_rect()
	var w := rect.size.x
	var walk: PackedByteArray = grid._walk
	var seen := PackedByteArray()
	seen.resize(walk.size())
	var queue := PackedInt32Array([(2 - rect.position.y) * w - rect.position.x])
	seen[queue[0]] = 1
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		for j: int in [i - w, i + w, i - 1 if i % w > 0 else -1, i + 1 if i % w < w - 1 else -1]:
			if j >= 0 and j < seen.size() and seen[j] == 0 and walk[j] == 1:
				seen[j] = 1
				queue.append(j)
	return {"seen": seen, "rect": rect}

func _reached(flood: Dictionary, c: Vector2i) -> bool:
	var r: Rect2i = flood.rect
	return r.has_point(c) and flood.seen[(c.y - r.position.y) * r.size.x + c.x - r.position.x] == 1

func _check_taverns() -> void:
	var flood := _flood()
	var places := _places()
	_check(places.size() == SETTLEMENTS and housing.inns().size() == SETTLEMENTS, "taverna em cada cidade e vila (%d)" % housing.inns().size())
	var fleet: Dictionary = get_first_node_in_group("travel_vehicles").vehicles
	for s: Dictionary in places:
		var id: String = s.id
		var inn: Dictionary = housing.inn(id)
		_check(not inn.is_empty() and housing.rent_price(id) > 0, "%s: taverna com diária" % id)
		if inn.is_empty():
			continue
		_check(inn.beds.size() >= (3 if s.type != "village" else 2), "%s: camas" % id)
		_check(_reached(flood, housing.doorstep(id)) and not inn.rect.has_point(housing.doorstep(id)), "%s: porta alcançável" % id)
		for bed: Vector2i in inn.beds:
			_check([Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(2, 0), Vector2i(0, 2), Vector2i(1, 2)].any(func(d: Vector2i) -> bool: return _reached(flood, bed + d)), "%s: cama %s alcançável" % [id, bed])
			_check(housing.inn_at(bed) == id, "%s: cama %s é da casa" % [id, bed])
		var keeper := _npc("inn_keeper_" + id)
		_check(keeper != null and inn.rect.has_point(grid.world_to_cell(keeper.global_position)), "%s: alguém cuida da taverna" % id)
		var stop: Node = Travel.stop_npc(self, "cart", id)
		_check(stop != null, "%s: cocheiro" % id)
		if stop == null:
			continue
		_check(fleet.has("cart/" + id), "%s: carroça estacionada" % id)
		_check(_reached(flood, Travel.stop_cell(self, "cart", id)), "%s: parada alcançável" % id)
		_check(_g("DialogueDB").has_dialogue(stop.dialogue_id), "%s: o cocheiro fala" % id)
		_check(Vector2(grid.world_to_cell(stop.global_position) - Vector2i(s.cell[0], s.cell[1])).length() < 70.0, "%s: cocheiro perto" % id)

func _talk(npc: Node) -> Node:
	npc.interact()
	await _wait(1)
	return _main.get_node("DialoguePanel")

func _press(panel: Node, part: String) -> bool:
	for b in panel.choices_box.get_children():
		if part in b.text and not b.disabled:
			b.pressed.emit()
			await _wait(1)
			return true
	return false

func _check_home() -> void:
	_check(housing.residence == "" and not recall.start(), "sem residência não há Retorno")
	for id: String in ["musgo", "solmorto", "lareira", "musgo"]:
		var panel: Node = await _talk(_npc("inn_keeper_" + id))
		_check(await _press(panel, "minha residência"), "%s: oferece a residência" % id)
		_check(housing.residence == id, "%s: residência trocada" % id)
		_check("Sua residência é aqui" in panel.lines_label.get_parsed_text() and not await _press(panel, "minha residência"), "%s: a conversa mostra" % id)
		panel._close()
		await _wait(1)
	# Alugar continua valendo nas vilas.
	_player().get_node("Inventory").gold = 500
	var panel: Node = await _talk(_npc("inn_keeper_musgo"))
	_check(await _press(panel, "Alugar um quarto") and housing.has_room("musgo") and _player().get_node("Inventory").gold == 480, "musgo: aluga o quarto")
	_check(housing.bed_refusal(housing.inn("musgo").beds[0]).is_empty(), "musgo: cama liberada")
	panel._close()
	await _wait(1)

func _at_home(id: String) -> bool:
	return _g("WorldManager").current_map_id == "overworld" and grid.cell_distance(grid.cell_of(_player()), housing.doorstep(id)) <= 2

## Espera a concentração em tempo de jogo acelerado.
func _finish_channel() -> void:
	Engine.time_scale = 6.0
	var t := 0.0
	while recall.is_channeling() and t < 9.0:
		await create_timer(0.1).timeout
		t += 0.1
	await create_timer(0.6).timeout
	Engine.time_scale = 1.0

func _check_recall() -> void:
	var hints: GDScript = load("res://scripts/globals/input_hints.gd")
	_check(hints.key("recall") == "H" and hints.pad("recall") == "Dv", "atalhos H e D-pad para baixo (%s)" % hints.hint("recall"))
	for a in InputMap.get_actions():
		# O 6º espaço divide o D-pad: toque lança, segurar chama o Retorno.
		if a not in [&"recall", &"cast_6"] and not String(a).begins_with("ui_"):
			for e in InputMap.action_get_events(a):
				_check(not (e is InputEventKey and e.physical_keycode == KEY_H) and not (e is InputEventJoypadButton and e.button_index == JOY_BUTTON_DPAD_DOWN), "%s não usa os mesmos botões" % a)
	var bar: Node = _main.find_child("SpellBar", true, false)
	_check(bar != null and bar._recall_panel != null and "Aldeia do Musgo" in bar._recall_panel.tooltip_text, "o Retorno tem lugar na barra")
	_jump(Vector2i(0, 4))
	await _wait(4)
	await _key(KEY_H)
	await _wait(2)
	_check(recall.is_channeling(), "H começa a concentração")
	await _key(KEY_H)
	await _wait(2)
	_check(not recall.is_channeling(), "H de novo desiste")
	recall.start()
	var from: Vector2i = grid.cell_of(_player())
	_player()._mover.try_step(Vector2i.RIGHT, 140.0)
	await _wait(6)
	_check(not recall.is_channeling() and grid.cell_of(_player()) != from, "andar interrompe")
	_player().grid_sync()
	await _wait(3)
	recall.start()
	_player().get_node("Stats").damaged.emit(5, null)
	_check(not recall.is_channeling(), "apanhar interrompe")
	recall.start()
	_g("EventBus").spell_cast.emit("punch", _player())
	_check(not recall.is_channeling() and housing.recall_left == 0.0, "atacar interrompe sem gastar a recarga")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _wait(2)
	_check(recall.is_channeling(), "D-pad para baixo começa")
	await _finish_channel()
	_check(_at_home("musgo"), "chega à taverna de Musgo (%s)" % grid.cell_of(_player()))
	_check(housing.recall_left > RecallS.COOLDOWN - 60.0 and not recall.start(), "recarga começa na chegada (%.0f s)" % housing.recall_left)
	if bar:
		await _wait(2)
		_check((bar._parts[bar._recall_panel].cd_label as Label).text.ends_with("m"), "a barra mostra os minutos")
	# Inimigo atento por perto.
	housing.recall_left = 0.0
	var foe: Node2D = load("res://scenes/enemies/enemy.tscn").instantiate()
	foe.enemy_id = "wolf"
	foe.position = grid.cell_to_world(grid.nearest_free(grid.cell_of(_player()) + Vector2i(5, 1)))
	_g("WorldManager").get_current_map().add_child(foe)
	await _wait(2)
	foe._engaged = true
	_check(not recall.refusal().is_empty(), "em combate não dá")
	foe.queue_free()
	await _wait(2)
	# Montado continua montado.
	var mounts := _g("Mounts")
	mounts.owned.assign([mounts.catalog().keys()[0]])
	mounts.active = mounts.owned[0]
	_jump(Vector2i(0, 4))
	await _wait(3)
	_check(_player().riding.call_mount() and recall.start(), "montado também volta")
	await _finish_channel()
	_check(_at_home("musgo") and _player().riding.is_mounted(), "chega montado")
	_player().riding.dismount()

func _check_dungeon_recall() -> void:
	housing.set_residence("solmorto")
	housing.recall_left = 0.0
	_g("WorldManager").load_map_now("crypt")
	await _wait(5)
	for e in get_nodes_in_group("enemy"):
		e.set_physics_process(false)
		e._engaged = false
	_check(recall.start(), "de dentro da masmorra (%s)" % recall.refusal())
	await _finish_channel()
	var t := 0.0
	while not _at_home("solmorto") and t < 15.0:
		await create_timer(0.2).timeout
		t += 0.2
	_check(_at_home("solmorto") and housing.recall_left > 0.0, "da masmorra para Solmorto (%s)" % grid.cell_of(_player()))

func _check_save() -> void:
	housing.recall_left = 300.0
	var saves := _g("SaveSystem")
	_check(saves.save_game(), "salva")
	housing.set_residence("duna")
	housing.recall_left = 0.0
	_check(saves.load_game(), "carrega")
	await _wait(3)
	_check(housing.residence == "solmorto" and housing.recall_left > 290.0, "residência e recarga voltam do save (%s, %.0f)" % [housing.residence, housing.recall_left])
	housing.deserialize({"residence": "lugar_que_sumiu"})
	_check(housing.residence == "" and housing.recall_left == 0.0, "residência desconhecida some")
	housing.deserialize({})
	_check(housing.residence == "", "save antigo começa sem residência")

func _check_travel() -> void:
	var fog := _g("MapFog")
	var panel: Node = _main.get_node("DialoguePanel")
	for s: Dictionary in _places():
		fog.reveal("overworld", Vector2i(s.cell[0], s.cell[1]), 6)
	_player().get_node("Inventory").gold = 5000
	var stop: Node = Travel.stop_npc(self, "cart", "duna")
	_check(Travel.options(self, "cart", "duna").all(func(o: Dictionary) -> bool: return o.open), "o centro visitado abre a parada")
	await _talk(stop)
	_check(await _press(panel, "viajar de carroça"), "abre os destinos")
	var seen := {}
	for page in 3:
		var stops: Array = panel.choices_box.get_children().filter(func(b: Node) -> bool: return b.has_meta("travel_to"))
		_check(stops.size() <= 8 and panel.get_node("Root").get_global_rect().position.y >= 0.0, "página %d cabe na tela (%d)" % [page + 1, stops.size()])
		for b in stops:
			seen[b.get_meta("travel_to")] = true
		await _press(panel, "Outros destinos")
	_check(seen.size() == SETTLEMENTS - 1, "todos os destinos (%d)" % seen.size())
	panel._close()
	_check(Travel.go(self, "cart", "duna", "corvos", true) == "", "parte de vila para vila")
	await _wait(2)
	_check(grid.cell_distance(grid.cell_of(_player()), Travel.stop_cell(self, "cart", "corvos")) <= 1, "chega à parada")

func _check_icons() -> void:
	var sheet: Texture2D = Icons.SHEET
	_check(sheet.get_size() == Vector2(Icons.CELL * Icons.NAMES.size(), Icons.CELL), "uma célula por ícone")
	housing.set_residence("corvos")
	var started := Time.get_ticks_usec()
	var points: Array = Icons.points(self, "overworld", false)
	print("ícones do mundo inteiro: %d em %.1f ms" % [points.size(), (Time.get_ticks_usec() - started) / 1000.0])
	var kinds := {}
	for p: Dictionary in points:
		kinds[p.kind] = int(kinds.get(p.kind, 0)) + 1
		_check(Icons.NAMES.has(p.kind) or (p.kind == "" and Icons.NAMES.has(p.quest)), "%s: ícone conhecido" % p.name)
	_check(kinds.get("coach") == SETTLEMENTS and kinds.get("tavern") == SETTLEMENTS - 1 and kinds.get("home") == 1, "cocheiros, tavernas e residência no mapa (%s)" % kinds)
	for id: String in ["guard", "musgo_ancia", "bastiao_guarda_s"]:
		var npc := _npc(id)
		_check(npc == null or Icons.service_of(npc) == "", "%s não tem ícone de serviço" % id)
	_check(points.size() < get_nodes_in_group("npc").size(), "nem todo NPC vai para o mapa (%d de %d)" % [points.size(), get_nodes_in_group("npc").size()])
	var map: Node = _main.get_node("HUD/WorldMap")
	map.open()
	await _wait(3)
	_check(map.is_open() and map._points.size() > 0, "mapa-múndi com os ícones")
	var shown: bool = map.show_legend
	await _key(KEY_L)
	await _wait(2)
	_check(map.show_legend != shown and map._legend.visible == map.show_legend, "L liga e desliga a legenda")
	await _key(KEY_L)
	await _wait(2)
	for step in 4:
		_check(map._legend.visible and map._legend.size.x > 100.0 and not map._legend.get_global_rect().intersects(map._view.get_global_rect()), "a legenda não cobre o mapa (zoom %.1f)" % map.zoom)
		map.zoom_by(2.5)
		await _wait(1)
	await _check_pin(map)
	map.close()
	await _wait(2)

## Botão do mouse na vista do mapa: aperta em `from` e solta em `to`.
func _mouse(map: Node, from: Vector2, to: Vector2) -> void:
	var base: Vector2 = map._view.get_global_rect().position
	for step in 3:
		var ev: InputEventMouse = InputEventMouseMotion.new() if step == 1 else InputEventMouseButton.new()
		ev.position = base + (from if step == 0 else to)
		ev.global_position = ev.position
		if step == 1:
			ev.relative = to - from
			ev.button_mask = MOUSE_BUTTON_MASK_LEFT
		else:
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = step == 0
		root.push_input(ev, true)
		await process_frame

func _check_pin(map: Node) -> void:
	Pin.reset()
	map.zoom = 4.0
	map.center_on_player()
	await _wait(2)
	var at := Vector2(300, 200)
	var img: Vector2 = map.view_to_img(at)
	var cell := Vector2i(img.floor()) + Vector2i(map._origin)
	await _mouse(map, at, at)
	_check(Pin.is_on("overworld") and Pin.cell == cell, "clique marca a célula clicada (%s, esperado %s)" % [Pin.cell, cell])
	var center: Vector2 = map.view_center
	await _mouse(map, Vector2(500, 300), Vector2(420, 260))
	_check(Pin.cell == cell and map.view_center != center, "arrastar move o mapa e não marca")
	await _mouse(map, Vector2(500, 100), Vector2(500, 100))
	_check(Pin.is_on("overworld") and Pin.cell != cell, "outro clique muda o marcador de lugar")
	var tip: Vector2 = map._pin_view()
	await _mouse(map, tip, tip)
	_check(not Pin.is_on("overworld"), "clique no marcador tira")
	await _key(KEY_G)
	_check(Pin.is_on("overworld") and map._cross, "G marca no centro da vista")
	await _key(KEY_G)
	_check(not Pin.is_on("overworld"), "G de novo tira")
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = JOY_BUTTON_X
		ev.pressed = pressed
		root.push_input(ev)
	await _wait(2)
	_check(Pin.is_on("overworld"), "X no controle marca")
	map.view_center = Vector2.ZERO
	map.zoom = 1.0
	map.mark(Vector2(2, 2))
	_check(Pin.is_on("overworld"), "clique fora do mapa não mexe no marcador")
	Pin.place("overworld", Vector2i(37, -12))
	var saves := _g("SaveSystem")
	_check(saves.save_game(), "salva com o marcador")
	Pin.reset()
	_check(saves.load_game() and Pin.is_on("overworld") and Pin.cell == Vector2i(37, -12), "marcador volta do save")
	_check(not Pin.is_on("crypt"), "marcador só vale no mapa dele")
	for bad: Variant in [null, {}, [], {"map": "overworld"}, {"map": "overworld", "cell": [1]}]:
		Pin.deserialize(bad)
		_check(Pin.map_id == "", "save sem marcador (%s)" % [bad])

func _snap(file: String, frames := 25) -> void:
	await _wait(frames)
	root.get_texture().get_image().save_png(shots.path_join(file + ".png"))

func _take_shots() -> void:
	DirAccess.make_dir_recursive_absolute(shots)
	_g("GameClock").set_hour(12.0)
	var fog := _g("MapFog")
	for s: Dictionary in _places():
		fog.reveal("overworld", Vector2i(s.cell[0], s.cell[1]), 60)
	housing.set_residence("musgo")
	var map: Node = _main.get_node("HUD/WorldMap")
	for id: String in ["musgo", "trigal", "duna", "nevasca"]:
		_jump(housing.doorstep(id))
		await _snap("taverna_" + id, 45)
	_jump(housing.doorstep("musgo"))
	await _wait(20)
	recall.start()
	await create_timer(3.2).timeout
	await _snap("retorno", 1)
	recall.cancel()
	_jump(Vector2i(0, 4))
	await _snap("minimapa_bastiao", 40)
	map.open()
	await _snap("mapa_longe")
	map.zoom_by(4.0)
	await _snap("mapa_medio")
	map.zoom_by(3.0)
	await _snap("mapa_perto")
	map.toggle_legend()
	await _snap("mapa_sem_legenda")
	map.toggle_legend()
	map.zoom = 4.0
	map.center_on_player()
	map.mark(map._view.size / 2.0 + Vector2(60, 40))
	await _snap("marcador_mapa")
	map.close()
	Pin.place("overworld", Vector2i(-8, 12))
	await _snap("marcador_perto", 40)
	Pin.place("overworld", Vector2i(120, 30))
	var mini: Node = _main.get_node("HUD").minimap
	await _snap("marcador_longe")
	mini.set_mode(1)
	await _snap("minimapa_grande", 40)
	mini.set_mode(0)
	_player().get_node("Inventory").gold = 900
	(await _talk(Travel.stop_npc(self, "cart", "musgo")))
	await _press(_main.get_node("DialoguePanel"), "viajar de carroça")
	await _snap("destinos")
	_main.get_node("DialoguePanel")._close()
	await _talk(_npc("inn_keeper_trigal"))
	await _snap("estalajadeira")
	_main.get_node("DialoguePanel")._close()
