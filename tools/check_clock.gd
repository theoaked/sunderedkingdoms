extends "res://tools/check_menu_v8.gd"
## Relógio do jogo: períodos, pausa, saltos de tempo, descanso, viagem, portal,
## bônus de XP, cama, luz do dia, indicador do HUD e save v7.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_clock.gd -- --save-path=<tmp>/

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_clock: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	UIPauseS = load("res://scenes/ui/ui_pause.gd")
	await _new_game("knight")
	_unpause()
	_check_periods()
	await _check_running()
	_check_skip()
	_check_sleep()
	await _check_loaded_waits()
	await _check_travel()
	await _check_portal()
	_check_xp()
	await _check_bed()
	await _check_light()
	await _check_hud()
	await _check_save()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_clock: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(1 if _fails.size() else 0)

func _check_periods() -> void:
	var clock := _g("GameClock")
	_check(clock.day() == 1 and clock.hour() >= 8.0 and clock.hour() < 9.0, "partida nova começa no dia 1 às 08:00 (%s)" % clock.clock_text())
	for c in [[0.0, "noite"], [4.99, "noite"], [5.0, "manha"], [11.9, "manha"], [12.0, "tarde"], [17.9, "tarde"], [18.0, "noite"], [23.9, "noite"]]:
		clock.set_hour(c[0])
		_check(clock.period() == c[1], "%.1f h é %s (%s)" % [c[0], c[1], clock.period()])
	clock.set_hour(13.5)
	_check(clock.clock_text() == "13:30", "hora formatada (%s)" % clock.clock_text())
	var seen: Array = []
	var cb := func(p: String): seen.append(p)
	clock.period_changed.connect(cb)
	for h in [6.0, 13.0, 14.0, 20.0]:
		clock.set_hour(h)
	clock.period_changed.disconnect(cb)
	_check(seen == ["manha", "tarde", "noite"], "um aviso por troca de período (%s)" % [seen])

func _check_running() -> void:
	var clock := _g("GameClock")
	var before: float = clock.minutes
	await _wait(20)
	_check(clock.minutes > before, "o relógio anda em jogo")
	paused = true
	await _wait(2)
	before = clock.minutes
	await _wait(20)
	_check(clock.minutes == before, "o relógio para na pausa")
	paused = false

func _check_skip() -> void:
	var clock := _g("GameClock")
	var world := _g("WorldManager")
	world.schedule_respawn("teste:a", 100.0)
	world.schedule_respawn("teste:b", 1000.0)
	world.mark_pickup_collected("teste:item")
	var played: float = world.play_time
	var pickup: float = world.pickup_respawn_left("teste:item")
	var minutes: float = clock.minutes
	clock.advance(2.0)
	_check(is_equal_approx(clock.minutes, minutes + 120.0), "salto de 2 h")
	_check(world.respawn_left("teste:a") == 0.0, "o salto termina a espera curta")
	_check(absf(world.respawn_left("teste:b") - 880.0) < 1.0, "e desconta da longa (%.1f)" % world.respawn_left("teste:b"))
	_check(absf(maxf(0.0, pickup - 120.0) - world.pickup_respawn_left("teste:item")) < 1.0, "itens do mapa também")
	_check(world.play_time == played, "tempo de partida não muda")

func _check_sleep() -> void:
	var clock := _g("GameClock")
	clock.reset()
	clock.set_hour(22.0)
	_check(clock.can_sleep() and is_equal_approx(clock.sleep_hours(), 8.0), "às 22 h dorme até as 6")
	clock.sleep()
	_check(clock.clock_text() == "06:00" and clock.day() == 2, "acorda às 06:00 do dia 2 (%s, %d)" % [clock.clock_text(), clock.day()])
	_check(clock.is_rested() and is_equal_approx(clock.xp_bonus(), 0.10) and is_equal_approx(clock.rested_left(), 1440.0), "descanso de 24 h com +10%")
	_check(not clock.can_sleep(), "sem sono logo depois de acordar")
	clock.advance(12.0)
	_check(clock.can_sleep() and clock.is_rested(), "12 h depois já pode dormir")
	_check(is_equal_approx(clock.sleep_hours(), 12.0), "às 18 h dorme até as 6")
	clock.advance(12.0)
	_check(not clock.is_rested() and clock.xp_bonus() == 0.0, "o descanso acaba em 24 h")
	clock.set_hour(13.0)
	_check(is_equal_approx(clock.sleep_hours(), 8.0), "de dia dorme 8 h")
	clock.set_hour(4.5)
	_check(is_equal_approx(clock.sleep_hours(), 1.5), "de madrugada dorme até as 6")

## Esperas em memória (spawner e item já carregados) também andam no salto.
func _check_loaded_waits() -> void:
	var clock := _g("GameClock")
	var item: Node = null
	var spawner: Node = null
	for n in _g("WorldManager").get_current_map().find_children("*", "", true, false):
		if item == null and n.has_method("_schedule_respawn"):
			item = n
		if spawner == null and n.has_method("get_rank") and n.has_method("respawn_key") and n.get_rank() != "boss":
			spawner = n
	_check(spawner != null, "há um ponto de inimigos carregado")
	if spawner:
		spawner._timer.start(500.0)
		clock.advance(2.0)
		_check(absf(spawner._timer.time_left - 380.0) < 2.0, "espera do inimigo carregado desconta 2 h (%.0f)" % spawner._timer.time_left)
		spawner._timer.stop()
	if item == null:
		item = load("res://scenes/world/item_pickup.tscn").instantiate()
	_check(item != null, "há um item de chão para testar")
	if item:
		if not item.is_inside_tree():
			_main.add_child(item)
		await _wait(1)
		item._schedule_respawn(500.0)
		clock.advance(2.0)
		_check(absf(item._wait.time_left - 380.0) < 2.0, "espera do item carregado desconta 2 h (%.0f)" % item._wait.time_left)

func _check_travel() -> void:
	var clock := _g("GameClock")
	var travel: Script = load("res://scripts/world/travel.gd")
	for net: String in ["cart", "boat"]:
		var ids: Array = travel.net(net).stops
		for to: String in ids.slice(1):
			var h: float = travel.hours(self, net, ids[0], to)
			var a: Vector2i = travel.stop_cell(self, net, ids[0])
			var d := Vector2(a).distance_to(Vector2(travel.stop_cell(self, net, to)))
			_check(h >= 1.0 and is_equal_approx(fmod(h, 0.5), 0.0) and absf(h - 1.0 - d / 80.0) <= 0.25, "%s: %s → %s leva %.1f h" % [net, ids[0], to, h])
			_check(is_equal_approx(h, travel.hours(self, net, to, ids[0])), "a volta leva o mesmo tempo")
	_check(travel.hours_text(3.5) == "3 h 30" and travel.hours_text(9.0) == "9 h", "duração por extenso")
	var net := "cart"
	var ids: Array = travel.net(net).stops
	_g("MapFog").reveal("overworld", travel.stop_cell(self, net, ids[1]))
	_player().get_node("Inventory").gold = 5000
	clock.reset()
	var said: Array = []
	var hear := func(m: String): said.append(m)
	_g("EventBus").toast_requested.connect(hear)
	var length: float = travel.hours(self, net, ids[0], ids[1])
	var refused: String = travel.go(self, net, ids[0], ids[1], true)
	_check(refused.is_empty(), "embarca (%s)" % refused)
	_check(is_equal_approx(clock.minutes, 480.0 + length * 60.0), "chega %.1f h depois (%s)" % [length, clock.clock_text()])
	_check(not said.is_empty() and String(said.back()).ends_with(clock.clock_text()), "o aviso traz a hora da chegada (%s)" % [said])
	_g("EventBus").toast_requested.disconnect(hear)
	await _wait(2)

func _check_portal() -> void:
	var clock := _g("GameClock")
	var portal: Script = load("res://scripts/abilities/portal.gd")
	var world := _g("WorldManager")
	clock.reset()
	_check(portal.travel(_player(), portal.find("bastiao"), true, 60.0), "portal para o Bastião")
	_check(is_equal_approx(clock.minutes, 540.0), "a travessia leva 1 h (%s)" % clock.clock_text())
	var gate: Node = get_first_node_in_group("portal_gate")
	_check(gate != null, "portal de volta")
	if gate:
		var m: float = clock.minutes
		gate.interact(_player())
		_check(absf(clock.minutes - m - 60.0) < 1.0, "a volta leva mais 1 h")
	# Travessia cancelada no meio do escurecimento não acontece depois.
	world.load_map_now("crypt")
	await _wait(3)
	portal.travel(_player(), portal.find("bastiao"))
	var before: float = clock.minutes
	world._on_player_died()
	await create_timer(1.2).timeout
	_check(world.current_map_id == "crypt" and clock.minutes - before < 10.0, "morrer durante o portal cancela a travessia")
	world.load_map_now("overworld")
	await _wait(4)
	_check(clock.minutes - before < 10.0, "e ela não acontece na próxima troca de mapa")

func _check_xp() -> void:
	var clock := _g("GameClock")
	var st: Node = _player().get_node("Stats")
	var gain := func() -> float:
		st.level = 50
		st.xp = 0
		st._xp_fraction = 0.0
		for i in 10:
			st.reward_xp(11)
		return st.xp + st._xp_fraction
	clock.reset()
	var normal: float = gain.call()
	clock.set_hour(22.0)
	clock.sleep()
	var rested: float = gain.call()
	_check(is_equal_approx(normal, 110.0 * _g("GameOptions").xp_multiplier), "XP sem descanso (%.2f)" % normal)
	_check(absf(rested - normal * 1.1) < 0.01, "descansado rende +10%% (%.2f → %.2f)" % [normal, rested])
	st.level = 1
	st.xp = 0
	st._recompute_max_stats()
	st.refresh()

func _check_bed() -> void:
	var clock := _g("GameClock")
	var housing := _g("Housing")
	var bed: Script = load("res://scripts/world/bed.gd")
	var cell: Vector2i = _g("Grid").cell_of(_player())
	var lots: Dictionary = housing._lots
	housing._lots = {"inns": {"bastiao": {"rect": [cell.x - 2, cell.y - 2, 5, 5], "beds": [[cell.x, cell.y]], "door": [cell.x, cell.y + 2]}}}
	var said: Array = []
	var hear := func(m: String): said.append(m)
	_g("EventBus").toast_requested.connect(hear)
	var st: Node = _player().get_node("Stats")
	clock.reset()
	housing.reset()
	var m: float = clock.minutes
	_check(not bed.try_sleep(self, cell + Vector2i(40, 40), true) and said.back() == "Esta cama tem dono.", "cama alheia recusa")
	_check(not bed.try_sleep(self, cell, true) and "Alugue" in said.back(), "sem quarto alugado recusa")
	housing.rents = {"bastiao": clock.minutes + 3000.0}
	clock.last_sleep = clock.minutes
	_check(not bed.try_sleep(self, cell, true) and "sono" in said.back(), "sem sono recusa")
	clock.reset()
	clock.set_hour(22.0)
	var foe := FakeFoe.new()
	_main.add_child(foe)
	foe.global_position = _player().global_position + Vector2(96, 0)
	_check(not bed.try_sleep(self, cell, true) and "inimigos" in said.back(), "inimigo em combate perto recusa")
	foe._engaged = false
	_check(clock.hour() == 22.0 or clock.minutes - m < 900.0, "recusa não gasta tempo")
	st.hp = 5
	st.stamina = 0.0
	_check(bed.try_sleep(self, cell, true), "dorme no quarto alugado")
	foe.queue_free()
	_check(clock.clock_text() == "06:00" and clock.is_rested(), "acorda às 06:00 descansado (%s)" % clock.clock_text())
	_check(st.hp == st.max_hp and st.mana == st.max_mana and st.stamina == st.max_stamina, "barras cheias")
	_check(said.back() == bed.WAKE_TEXT, "aviso de descanso")
	# Pelo ponto de interação, com o escurecimento.
	clock.advance(16.0)
	housing.rents = {"bastiao": clock.minutes + 3000.0}
	var spot: Node = bed.place(_g("WorldManager").get_current_map(), cell)
	_check(spot.is_in_group("interactable") and spot.get_interact_label() == "Dormir", "ponto de interação na cama")
	spot.interact(_player())
	await _wait(2)
	_check(paused, "o jogo para enquanto dorme")
	await create_timer(4.0).timeout
	_check(not paused and clock.clock_text().begins_with("06:0"), "acorda depois do escurecimento (%s)" % clock.clock_text())
	spot.queue_free()
	housing._lots = lots
	_g("EventBus").toast_requested.disconnect(hear)

class FakeRelief extends Node:
	var near := Vector2.ZERO
	var calls := 0
	func _init() -> void:
		add_to_group("overworld_relief")
	func doorway_offset(_cell: Vector2i) -> Vector2:
		return Vector2.ZERO
	func light_points(_area: Rect2i) -> Array:
		calls += 1
		return [{"pos": near, "color": Color(1, 0.7, 0.4), "radius": 90.0},
			{"pos": near + Vector2(4000, 0), "color": Color(1, 0.7, 0.4), "radius": 90.0}]

class FakeFoe extends Node2D:
	var _engaged := true
	func _ready() -> void:
		add_to_group("enemy")

func _check_light() -> void:
	var clock := _g("GameClock")
	var world := _g("WorldManager")
	var light: Node = world.get_current_map().get_node_or_null("DayLight")
	_check(light != null, "mundo aberto tem luz do dia")
	if light == null:
		return
	for c in [[9.0, false, false], [16.0, true, false], [23.0, true, true], [3.0, true, true]]:
		clock.set_hour(c[0])
		await _wait(2)
		_check(light.visible == c[1] and (light.dark > 0.0) == c[2], "%.0f h: véu %s, luzes %s" % [c[0], light.visible, light.dark > 0.0])
	var last: Color = light.tint_at(0.0)
	var jump := 0.0
	for i in range(1, 1441):
		var now: Color = light.tint_at(i / 60.0)
		jump = maxf(jump, maxf(absf(now.r - last.r), absf(now.b - last.b)))
		last = now
	_check(jump < 0.03, "a cor nunca salta (%.3f por minuto)" % jump)
	var drawn: int = light.drawn
	var lamp: Node2D = light.add_light(world.get_current_map(), _player().position + Vector2(64, 0), 90.0, Color(1, 0.7, 0.4))
	await _wait(2)
	_check(light.drawn == drawn + 1, "add_light acende uma luz (%d → %d)" % [drawn, light.drawn])
	lamp.queue_free()
	await _wait(2)
	_check(light.drawn == drawn, "e some com o nó")
	# Contrato light_points(area) do relevo, com um relevo de mentira.
	var relief := get_first_node_in_group("overworld_relief")
	relief.remove_from_group("overworld_relief")
	light._points_area = Rect2i()
	await _wait(3)
	drawn = light.drawn
	var fake := FakeRelief.new()
	fake.near = _player().position + Vector2(80, 0)
	_main.add_child(fake)
	light._points_area = Rect2i()
	await _wait(3)
	_check(light.drawn == drawn + 1, "acende só as luzes do relevo à vista (%d → %d)" % [drawn, light.drawn])
	_check(fake.calls == 1, "não repete o pedido com a câmera parada (%d)" % fake.calls)
	fake.free()
	relief.add_to_group("overworld_relief")
	light._points_area = Rect2i()
	world.load_map_now("crypt")
	await _wait(3)
	_check(world.get_current_map().get_node_or_null("DayLight") == null, "masmorra não escurece")
	world.load_map_now("overworld")
	await _wait(4)
	_check(world.get_current_map().has_node("DayLight"), "a luz volta com o mundo aberto")

func _check_hud() -> void:
	var clock := _g("GameClock")
	var hud: Node = _main.get_node("HUD")
	var box: Control = hud.clock
	var map: Control = hud.minimap
	clock.reset()
	clock.set_hour(21.5)
	await _wait(3)
	_check(box._hour.text.begins_with("21:3") and box._period.text == clock.period_name(), "HUD mostra a hora e o período (%s %s)" % [box._hour.text, box._period.text])
	_check(not box._bed.visible, "sem descanso, sem cama")
	clock.sleep()
	await _wait(3)
	_check(box._bed.visible and box._rest.text == "24 h" and "Descansado" in box.tooltip_text, "descanso e tempo restante (%s)" % box._rest.text)
	_check("+10% descanso" in hud.level_badge.tooltip_text, "tooltip do XP cita o descanso")
	var screen := hud.root_ctl.get_global_rect() as Rect2
	for mode in 3:
		map.set_mode(mode)
		await _wait(3)
		var r := box.get_global_rect()
		_check(screen.encloses(r), "minimapa %d: relógio dentro da tela (%s)" % [mode, r])
		if map.visible:
			_check(not r.intersects(map.get_global_rect()), "minimapa %d: relógio não cobre o mapa" % mode)
		for other: Control in [hud.quest_tracker, hud.boss_bar, hud.toast]:
			_check(not r.intersects(other.get_global_rect()), "minimapa %d: relógio não cobre %s" % [mode, other.name])
	map.set_mode(0)
	await _wait(1)

func _check_save() -> void:
	var clock := _g("GameClock")
	var housing := _g("Housing")
	var saves := _g("SaveSystem")
	clock.set_hour(21.25)
	clock.sleep()
	housing.owned = {"solmorto": {"furniture": []}}
	housing.rents = {"bastiao": clock.minutes + 60.0}
	var minutes: float = clock.minutes
	_check(saves.save_game(), "salva")
	clock.reset()
	housing.reset()
	_check(saves.load_game(), "carrega")
	_check(absf(clock.minutes - minutes) < 1.0 and clock.is_rested(), "relógio e descanso voltam")
	_check(housing.owns("solmorto") and housing.has_room("bastiao"), "casa e quarto voltam")
	var old: Dictionary = saves.read_slot(1)
	old.version = 6
	old.erase("clock")
	old.erase("housing")
	_check(saves.restore_game(old, 1), "save v6 carrega")
	_check(clock.day() == 1 and clock.clock_text() == "08:00" and not clock.is_rested(), "save antigo começa às 08:00")
	_check(housing.owned.is_empty() and housing.rents.is_empty(), "save antigo começa sem casa")
	await _wait(2)
