extends "res://tools/check_ground.gd"
## Conjuração da Faísca do Vento, corda puxada do arco, corrida de quem é atingido de longe e
## sangramento da Maré de Ossos.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_cast.gd -- --save-path=<tmp>/ [--shots=<pasta>]

var C: Node

func _ice() -> void:
	C = P.get_node("SpellCaster")
	C.set_primary("wind_spark")
	await _cast_time()
	await _cancel()
	await _bow()
	await _chase()
	await _bones()

func _shock() -> void: pass
func _vapor() -> void: pass
func _cloud() -> void: pass
func _bush_areas() -> void: pass
func _water() -> void: pass

func _shots_out() -> Array:
	return get_nodes_in_group("projectile").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())

func _point(at: Vector2) -> void:
	P._aim_source = P.AimSource.MOUSE
	P._has_mouse_screen = true
	P._mouse_screen = P.get_canvas_transform() * at

func _rest() -> void:
	C.cancel_channel()
	for n in _shots_out():
		n.queue_free()
	await create_timer(0.6).timeout

func _cast_time() -> void:
	await _rest()
	var fired := [0]
	var count := func(id: String, _who: Node) -> void:
		if id == "wind_spark":
			fired[0] += 1
	_g("EventBus").spell_cast.connect(count)
	_point(_at(5))
	_check(C.cast_primary() and C.is_channeling() and _shots_out().is_empty(), "o clique começa a conjurar, sem projétil")
	_check(not C.cast_primary(), "não recomeça no meio")
	var start := Engine.get_physics_frames()
	for i in 9:
		await physics_frame
	# A mira que vale é a do disparo.
	_point(P.global_position + Vector2(0, 160))
	var t := 0
	while _shots_out().is_empty() and t < 60:
		await physics_frame
		t += 1
	t = Engine.get_physics_frames() - start
	_check(t >= 17 and t <= 21, "sai 0,3 s depois do clique (%d quadros de 60 por segundo)" % t)
	_check(_shots_out().size() == 1 and _shots_out()[0].direction.y > 0.9, "para onde se mira no disparo")
	_check(not C.is_channeling(), "e a conjuração acaba")
	await _rest()
	_point(_at(5))
	C.cast_primary()
	for i in 12:
		await physics_frame
	await _shot("conjurando.png")
	await _rest()
	# Segurar o botão: a espera e o gesto são os mesmos em todo disparo.
	var vis: Node = P.get_node("Visual")
	var casts := []
	var poses := []
	Input.action_press("attack")
	for i in 120:
		await physics_frame
		if C.is_channeling():
			poses.append(vis._frame)
		elif not poses.is_empty():
			casts.append(poses)
			poses = []
	Input.action_release("attack")
	var same := func(c: Array) -> bool:
		return absi(c.size() - casts[0].size()) <= 1 and [2, 3, 4].all(func(f: int) -> bool: return absi(c.count(f) - casts[0].count(f)) <= 2)
	_check(casts.size() >= 4 and casts.all(same), "segurando, todo disparo conjura igual (%s quadros)" % [casts.map(func(c: Array) -> int: return c.size())])
	await _rest()
	# Segurar o botão e fugir andando.
	fired[0] = 0
	_point(_at(-8))
	var from: Vector2 = P.global_position
	Input.action_press("move_left")
	Input.action_press("attack")
	var frames := 0
	while frames < 108:
		await physics_frame
		frames += 1
	Input.action_release("attack")
	Input.action_release("move_left")
	var speed: float = from.distance_to(P.global_position) / (frames / 60.0)
	_check(fired[0] >= 3 and fired[0] <= 5, "o ritmo dos disparos não muda (%d em 1,8 s)" % fired[0])
	_check(speed > 70.0 and speed < 105.0, "fugir atirando fica mais lento (%.0f px/s, andando são 140)" % speed)
	_g("EventBus").spell_cast.disconnect(count)
	await _rest()
	await _place(_corridor())

func _cancel() -> void:
	_point(_at(5))
	C.cast_primary()
	await _wait(4)
	S.take_damage(5, null)
	_check(C.is_channeling(), "levar um golpe não interrompe")
	S.stamina = S.max_stamina
	_check(D.start(), "esquiva no meio")
	_check(not C.is_channeling() and C.get_primary_cooldown() <= 0.0, "a esquiva interrompe e devolve a recarga")
	await create_timer(0.5).timeout
	_check(_shots_out().is_empty(), "e nada sai")
	await _rest()
	S.mana = S.max_mana
	C.set_loadout(["heal_self", "magic_bolt"] as Array[String])
	S.hp = S.max_hp / 2
	var hp: int = S.hp
	C.cast_primary()
	_check(C.cast(0) and not C.is_channeling() and S.hp > hp, "uma técnica passa na frente")
	await _rest()
	C.cast_primary()
	_check(C.cast(1) and C.is_channeling() and _shots_out().is_empty(), "a que se prepara toma o lugar do ataque")
	await create_timer(0.45).timeout
	_check(_shots_out().size() == 1, "e só ela sai (%d)" % _shots_out().size())
	await _rest()
	C.cast_primary()
	P.ailments.stun(0.3)
	await _wait(3)
	_check(not C.is_channeling(), "atordoado não conjura")
	P.ailments.clear()
	C.set_loadout(["wind_spark"] as Array[String])
	await _rest()
	_check(C.cast_primary() and C.is_channeling(), "vale também com a Faísca na barra")
	await _rest()
	await _place(_corridor())

## A criatura começa a 5 passos e o jogador foge atirando nela por 4 s.
## Devolve a menor distância, em passos.
func _flee(id: String, rush: bool) -> int:
	await _place(_road())
	var e := await _wild(id, Vector2i(2, 0))
	e.stats.max_hp = 100000
	e.stats.hp = 100000
	e._mover.teleport(P.global_position + Vector2(32 * 5, 0))
	var from: Vector2i = P.get_cell()
	Input.action_press("move_left")
	var near := 99
	for i in 240:
		_point(e.global_position)
		C.cast_primary()
		if not rush:
			e._rush_left = 0.0
		await physics_frame
		near = mini(near, G.cell_distance(P.get_cell(), G.world_to_cell(e.global_position)))
		if near <= 1:
			break
	print("  %s: %s, jogador andou %d passos, chegou a %d passos" % [id, "correndo" if rush else "andando", from.x - P.get_cell().x, near])
	Input.action_release("move_left")
	e.queue_free()
	await _rest()
	return near

func _bow() -> void:
	P.equipment.equip_direct("short_bow")
	C.set_loadout(["arrow_shot"] as Array[String])
	_check(C.set_primary("arrow_basic"), "Flecha Simples no ataque padrão")
	await _rest()
	# Flecha Simples: puxa como a Faísca.
	S.stamina = S.max_stamina
	_point(_at(6))
	_check(C.cast_primary() and _shots_out().is_empty() and is_equal_approx(C.walk_factor(), 0.4), "a flecha espera a corda, a 40% do passo")
	for i in 11:
		await physics_frame
	await _shot("flecha_puxada.png")
	await _until_shot(30)
	_check(_shots_out().size() == 1 and not _shots_out()[0].pierce, "e sai uma flecha comum")
	await _wait(5)
	await _shot("flecha_solta.png")
	await _rest()
	# Disparo: três inimigos em linha, um tiro só.
	var foes := []
	for step in [3, 5, 7]:
		foes.append(await _target(step))
	S.stamina = S.max_stamina
	var full: float = S.stamina
	_point(_at(7))
	var hp := foes.map(func(e: Node) -> int: return e.stats.hp)
	T.apply(foes[0], "cold", 6.0)
	_check(C.cast(0) and C.is_channeling() and is_equal_approx(C.walk_factor(), 0.2), "Disparo puxa a corda quase parado")
	_check(S.stamina == full, "o vigor só sai no tiro")
	_check(not C.cast_primary() and C.is_channeling(), "segurar o ataque não desfaz o Disparo")
	var start := Engine.get_physics_frames()
	var loose := [0]
	_g("EventBus").spell_cast.connect(func(_id: String, _who: Node) -> void: loose[0] = Engine.get_physics_frames(), CONNECT_ONE_SHOT)
	for i in 4:
		for j in 8:
			await physics_frame
		await _shot("disparo_%d.png" % i)
	await _until_shot(40)
	var took: int = loose[0] - start
	_check(took >= 46 and took <= 51, "sai 0,8 s depois (%d quadros)" % took)
	_check(_shots_out().size() == 1 and _shots_out()[0].pierce, "uma flecha que atravessa")
	for i in 6:
		await physics_frame
	await _shot("disparo_voo_0.png")
	for i in 7:
		await physics_frame
	await _shot("disparo_voo_1.png")
	await create_timer(0.6).timeout
	var lost := []
	for i in 3:
		lost.append(hp[i] - foes[i].stats.hp)
	_check(lost.min() > 0, "fere os três em linha (%s)" % [lost])
	_check(not T.has(foes[0], "cold"), "é golpe pesado: estilhaça o gelado")
	_check(S.stamina < full and C._cooldowns[0] > 2.5, "cobra vigor e recarga")
	# Contra a Flecha Simples.
	C._cooldowns[0] = 0.0
	hp[1] = foes[1].stats.hp
	S.stamina = S.max_stamina
	_point(_at(3))
	foes[0].queue_free()
	await _wait(3)
	C.cast_primary()
	await create_timer(1.0).timeout
	var plain: int = hp[1] - foes[1].stats.hp
	_check(plain > 0 and lost[2] > plain * 2.3 and lost[2] < plain * 3.8, "bate umas 3 vezes a Flecha Simples (%d e %d)" % [lost[2], plain])
	# Esquivar devolve; sem vigor nem começa.
	await _rest()
	C._cooldowns[0] = 0.0
	S.stamina = S.max_stamina
	C.cast(0)
	await _wait(6)
	_check(D.start() and not C.is_channeling() and C._cooldowns[0] <= 0.0, "a esquiva interrompe e devolve a recarga")
	await create_timer(0.6).timeout
	_check(P.get_node("Visual")._hold <= 0.0, "a pose volta ao normal")
	S.stamina = 1.0
	_check(not C.cast(0) and not C.is_channeling(), "sem vigor, nem puxa")
	for e in foes:
		if is_instance_valid(e):
			e.queue_free()
	S.stamina = S.max_stamina
	C.set_primary("wind_spark")
	await _rest()
	await _place(_corridor())

func _until_shot(limit: int) -> void:
	while _shots_out().is_empty() and limit > 0:
		await physics_frame
		limit -= 1

## Faixa livre: 14 passos à esquerda e 6 à direita.
func _road() -> Vector2i:
	for y in range(-40, 41):
		for x in range(-40, 41):
			var c := AT + Vector2i(x, y)
			if range(-6, 15).all(func(i: int) -> bool: return G.is_walkable(c - Vector2i(i, 0))):
				return c
	return AT

func _chase() -> void:
	var e := await _wild("rat", Vector2i(4, 0))
	var calm: float = e.get_move_speed()
	e.stats.take_damage(1, P)
	_check(e.is_rushing() and e.get_move_speed() > calm * 1.5 and e.get_move_speed() < 140.0, "atingida de longe, corre (%.0f → %.0f)" % [calm, e.get_move_speed()])
	await _wait(3)
	e._mover.teleport(P.global_position + Vector2(32, 0))
	await _wait(4)
	_check(not e.is_rushing(), "e para de correr ao alcançar")
	e.stats.take_damage(1, P)
	_check(not e.is_rushing(), "golpe de perto não a faz correr")
	e._mover.teleport(P.global_position + Vector2(160, 0))
	e.rank = "boss"
	e.stats.take_damage(1, P)
	_check(not e.is_rushing(), "chefe não corre")
	e.queue_free()
	await _rest()
	var walks: int = await _flee("rat", false)
	var runs: int = await _flee("rat", true)
	_check(walks > 1 and runs <= 1, "o rato só alcança quem foge atirando porque corre (fica a %d; correndo, a %d)" % [walks, runs])

func _bones() -> void:
	var e := await _target(2)
	var hits := [0]
	e.stats.damaged.connect(func(_n: int, _s: Node) -> void: hits[0] += 1)
	S.mana = S.max_mana
	C.set_loadout(["bone_wave"] as Array[String])
	_check(C.cast(0), "Maré de Ossos sai")
	await _wait(3)
	_check(hits[0] >= 1 and not T.has(e, "bleeding"), "a primeira onda não sangra")
	await create_timer(0.5).timeout
	_check(T.has(e, "bleeding"), "a segunda sangra")
	S.hp = 100
	_hit(e, 50, "shadow")
	_check(S.hp > 100, "magia sombria vira cura (+%d)" % (S.hp - 100))
	var others := []
	for i in 4:
		var o := await _target(2 + i % 2)
		T.apply(o, "bleeding", 4.0, 1.0)
		others.append(o)
	await create_timer(0.8).timeout
	S.hp = 100
	for o in others:
		_hit(o, 50, "shadow")
	var got: int = S.hp - 100
	_check(got > 0 and got < S.max_hp * 0.12, "um bando que sangra cura uma vez por área (+%d)" % got)
	for o in others + [e]:
		o.queue_free()
	await _wipe()
