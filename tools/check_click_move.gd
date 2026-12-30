extends "res://tools/check_menu_v8.gd"
## Andar com o mouse (scripts/player/click_move.gd), com cliques de verdade.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_click_move.gd -- --save-path=<tmp>/

var P: Node2D
var G: Node
var C: Node2D

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_click_move: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	await _new_game("knight")
	_unpause()
	P = _player()
	G = _g("Grid")
	C = P.click_move
	for s in get_nodes_in_group("enemy_spawner"):
		s.queue_free()
	await _wait(10)
	await _off()
	_g("GameOptions").click_move = true
	await _ground()
	await _hold_and_keys()
	await _unreachable()
	await _friends()
	await _fight()
	await _long_walk()
	await _hover()
	print("check_click_move: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _button_at(world: Vector2, button: MouseButton, down: bool) -> void:
	var at: Vector2 = root.get_final_transform() * (P.get_canvas_transform() * world)
	var ev := InputEventMouseButton.new()
	ev.position = at
	ev.global_position = at
	ev.button_index = button
	ev.pressed = down
	Input.parse_input_event(ev)
	await process_frame

func _tap(world: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await _button_at(world, button, true)
	await _button_at(world, button, false)

func _until(done: Callable, seconds := 8.0) -> bool:
	var left := seconds
	while left > 0.0 and not done.call():
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
	return done.call()

## Célula livre à distância `steps` andando, a mais longe em linha reta.
func _spot(steps: int) -> Vector2i:
	for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var ok := true
		for i in range(1, steps + 1):
			ok = ok and G.can_enter(P.get_cell() + dir * i, P)
		if ok and C._friend_at(G.cell_to_world(P.get_cell() + dir * steps)) == null:
			return P.get_cell() + dir * steps
	return P.get_cell()

func _off() -> void:
	var from: Vector2i = P.get_cell()
	await _tap(G.cell_to_world(_spot(4)))
	await create_timer(0.6).timeout
	_check(P.get_cell() == from and not C.active(), "desligado: clicar no chão não anda")

func _ground() -> void:
	var goal := _spot(5)
	_check(goal != P.get_cell(), "há chão livre para o teste")
	var stamina: float = P.stats.stamina
	await _tap(G.cell_to_world(goal))
	_check(C.active(), "clique no chão marca o destino")
	_check(await _until(func() -> bool: return P.get_cell() == goal and not P.is_moving()), "anda até a célula clicada")
	_check(is_equal_approx(P.stats.stamina, stamina) or P.stats.stamina > stamina, "o clique no chão não ataca")
	_check(await _until(func() -> bool: return not C.active(), 2.0), "chegou, esquece o destino")

func _hold_and_keys() -> void:
	var goal := _spot(6)
	await _button_at(G.cell_to_world(goal), MOUSE_BUTTON_LEFT, true)
	await create_timer(0.8).timeout
	# O cursor parado na tela aponta para mais longe conforme a câmera anda.
	_check(C._held > C.HOLD and C._goal != goal, "segurar segue o cursor")
	await _button_at(P.global_position, MOUSE_BUTTON_LEFT, false)
	await create_timer(0.1).timeout
	_check(C._held < 0.0, "soltar para de seguir")
	C.cancel()
	await _until(func() -> bool: return not P.is_moving())
	await _tap(G.cell_to_world(_spot(5)))
	await create_timer(0.1).timeout
	var key := InputEventAction.new()
	key.action = "move_down"
	key.pressed = true
	Input.parse_input_event(key)
	_check(await _until(func() -> bool: return not C.active(), 1.0), "WASD cancela o destino")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await _until(func() -> bool: return not P.is_moving())
	# No controle, o modo não vale.
	await _tap(G.cell_to_world(_spot(5)))
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_UP
	pad.pressed = false
	Input.parse_input_event(pad)
	_check(await _until(func() -> bool: return not C.active(), 1.0), "usar o controle cancela")
	await _until(func() -> bool: return not P.is_moving())

func _unreachable() -> void:
	# Célula sólida mais próxima: chega perto e para, sem varrer o mapa.
	var solid := Vector2i.MAX
	for r in range(3, 14):
		for x in range(-r, r + 1):
			for y: int in [-r, r]:
				var c: Vector2i = P.get_cell() + Vector2i(x, y)
				if solid == Vector2i.MAX and not G.is_walkable(c) and C._friend_at(G.cell_to_world(c)) == null and C._enemy_at(G.cell_to_world(c)) == null:
					solid = c
	var t0 := Time.get_ticks_usec()
	C._route(P.get_cell(), P.get_cell() + Vector2i(40, 40))
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("  caminho mais caro: %.1f ms" % ms)
	_check(ms < 60.0, "caminho de 40 células é barato (%.1f ms)" % ms)
	var far := func() -> float: return Vector2(P.get_cell() - solid).length()
	var before: float = far.call()
	await _tap(G.cell_to_world(solid))
	_check(await _until(func() -> bool: return not C.active(), 12.0), "destino impossível não trava")
	_check(far.call() < before, "chega o mais perto que dá (%s, %.1f -> %.1f)" % [solid, before, far.call()])

func _friends() -> void:
	var npc: Node2D = null
	for n: Node2D in get_nodes_in_group("npc"):
		if n.has_method("interact") and n.is_in_group("interactable") and not n.get("npc_id") in ["", null] and n.is_visible_in_tree():
			if npc == null or P.global_position.distance_to(n.global_position) < P.global_position.distance_to(npc.global_position):
				npc = n
	_check(npc != null, "há alguém por perto")
	if npc == null:
		return
	P.global_position = G.cell_to_world(G.nearest_free(G.world_to_cell(npc.global_position) + Vector2i(0, 6), P))
	P.grid_sync()
	await create_timer(0.5).timeout
	await _point_at(npc.global_position)
	_check(C._hover == G.world_to_cell(npc.global_position) and C._hover_color == C.TILE_USE, "marca com quem se fala")
	await _tap(npc.global_position)
	var talk: Node = _main.get_node("DialoguePanel")
	_check(await _until(func() -> bool: return talk.visible or paused, 10.0), "clicar em alguém de longe vai até lá e conversa")
	_check(P.global_position.distance_to(npc.global_position) <= P.INTERACT_RANGE + 1.0, "conversa de perto")
	if talk.visible:
		talk._close()
	_unpause()
	_check(not C.active(), "conversou, esquece o destino")

func _enemy(cell: Vector2i) -> Node2D:
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", "rat")
	e.position = G.cell_to_world(cell)
	_main.get_node("World").add_child(e)
	await _wait(3)
	e.set_physics_process(false)
	var st := e.get_node("Stats")
	st.max_hp = 400
	st.hp = 400
	return e

func _fight() -> void:
	P.stats.invulnerable = true
	P.stats.max_stamina = 9999.0
	P.stats.stamina = 9999.0
	P.spell_caster.primary = "melee_strike"
	var e := await _enemy(_spot(5))
	await _tap(e.global_position)
	var st := e.get_node("Stats")
	_check(await _until(func() -> bool: return st.hp < st.max_hp, 10.0), "clicar no inimigo chega perto e bate")
	_check(P.get_locked_target() == e, "a mira trava no alvo clicado")
	var hp: int = st.hp
	_check(await _until(func() -> bool: return st.hp < hp, 5.0), "continua batendo sem segurar")
	# Clique no chão solta o alvo.
	await _tap(G.cell_to_world(_spot(4)))
	_check(P.get_locked_target() == null and not is_instance_valid(C._enemy), "clicar no chão larga o alvo")
	await _until(func() -> bool: return not C.active())
	# Botão direito ataca parado na direção do cursor.
	var from: Vector2i = P.get_cell()
	P._attack_cd = 0.0
	await _button_at(P.global_position + Vector2(200, 0), MOUSE_BUTTON_RIGHT, true)
	await physics_frame
	await physics_frame
	_check(P._attack_cd > 0.0 and P.get_cell() == from, "botão direito ataca sem andar")
	await _button_at(P.global_position + Vector2(200, 0), MOUSE_BUTTON_RIGHT, false)
	# Ataque à distância para antes de encostar.
	P.spell_caster.primary = "wind_spark"
	st.hp = st.max_hp
	P.stats.max_mana = 9999.0
	P.stats.mana = 9999.0
	await _tap(e.global_position)
	_check(P.spell_caster.get_primary() == "wind_spark", "ataque à distância escolhido")
	_check(await _until(func() -> bool: return st.hp < st.max_hp, 10.0), "ataque à distância acerta o alvo clicado")
	_check(G.cell_distance(P.get_cell(), G.cell_of(e)) >= 2, "sem precisar encostar")
	st.take_damage(99999, P)
	_check(await _until(func() -> bool: return not C.active(), 3.0), "o alvo cai e a perseguição acaba")
	P.spell_caster.primary = "melee_strike"

func _point_at(world: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = root.get_final_transform() * (P.get_canvas_transform() * world)
	ev.global_position = ev.position
	Input.parse_input_event(ev)
	await _wait(3)

func _hover() -> void:
	await create_timer(1.0).timeout
	var cell := _spot(3)
	await _point_at(G.cell_to_world(cell) + Vector2(9, -9))
	_check(C._hover == cell and C._hover_color == C.TILE_GROUND, "marca a célula sob o cursor")
	var e := await _enemy(_spot(4))
	await _point_at(e.global_position + Vector2(0, -20))
	_check(C._hover == G.world_to_cell(e.global_position) and C._hover_color == C.TILE_ENEMY, "no corpo do inimigo, marca a célula dele")
	e.queue_free()
	var t0 := Time.get_ticks_usec()
	for i in 100:
		C._process(0.0)
	var us := (Time.get_ticks_usec() - t0) / 100.0
	_check(us < 500.0, "marca barata por quadro (%.0f us)" % us)
	print("  marca: %.0f us por quadro" % us)
	paused = true
	await _wait(2)
	_check(C._hover == C.NOWHERE, "pausado, sem marca")
	paused = false
	_g("GameOptions").click_move = false
	await _wait(3)
	_check(C._hover == C.NOWHERE, "desligado, sem marca")

func _long_walk() -> void:
	# Teleporte no meio do caminho.
	C.press(G.cell_to_world(_spot(6)))
	await create_timer(0.3).timeout
	P.global_position += Vector2(320, 0)
	P.grid_sync()
	_check(not C.active(), "teleporte cancela")
