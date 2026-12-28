extends "res://tools/check_quest_content.gd"
## A ordem da guarda sem atalhos: com a fileira tampando a porta e o jogador
## do lado de fora, a luta ainda tem saída; e as casas douradas continuam
## abrindo o escudo. O check_quest_content_trono teleporta e não vê isso.
## Godot --headless --path . --script res://tools/check_guarda_palacio.gd -- --save-path=<pasta temporária>/

const ID := "trono_7"
const DOOR := Vector2i(329, -30)

func _file() -> String:
	return "trono"

func _check_data(_ids: Array) -> void:
	pass

func _fight() -> Node:
	return _quest_world().state_of(ID).get("battle")

func _play(id: String) -> void:
	if id != ID:
		_mark_done(id)
		return
	load("res://scripts/globals/debug_mode.gd").godmode = false
	Engine.time_scale = 3.0
	_open_condition(db.get_quest(id).when, id)
	var step := -1
	for i in db.get_quest(id).steps.size():
		if db.get_quest(id).steps[i].type == "boss":
			step = i
	log_._state[id] = {"status": 1, "progress": 0, "step": step}
	root.get_node("Story").touch(true)
	await _wait_frames()
	await _goto(DOOR)
	await _wait_until(func() -> bool: return is_instance_valid(_fight()), 30.0)
	var fight := _fight()
	if not _expect(is_instance_valid(fight), "a luta começou"):
		return
	var boss: Node = fight.boss
	var said: Array = []
	bus.toast_requested.connect(func(t: String) -> void: said.append(t))
	# Do lado de fora: o chefe segura o golpe e o jogo explica.
	await _calm(4.0)
	_expect(grid.cell_of(player).y >= DOOR.y and fight.is_shielded(), "de fora, escudo fechado")
	var full: int = boss.stats.hp
	boss.stats.take_damage(50, player)
	boss.stats.take_damage(50, player)
	_expect(boss.stats.hp == full, "escudo fechado segura o golpe")
	_expect(said.filter(func(t: String) -> bool: return t.begins_with("O escudo segura")).size() == 1, "aviso uma vez só: %s" % str(said))
	for n in 3:
		_expect(fight.alive() == 2 and fight.is_shielded(), "fase %d: dois guardas e escudo" % n)
		for m: Variant in fight.minions:
			if is_instance_valid(m):
				_expect([Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(d: Vector2i) -> bool: return grid.is_walkable(grid.cell_of(m) + d)), "fase %d: guarda preso" % n)
		if n == 1:
			# Um só guarda no chão não basta.
			_slay([fight.minions.filter(func(m: Variant) -> bool: return is_instance_valid(m) and not m._dying)[0]])
			await _calm(0.5)
			_expect(fight.is_shielded(), "um guarda de pé mantém o escudo")
		if n == 2:
			# Última fase: pelas casas douradas, com os guardas vivos.
			await _goto(fight.steps()[1])
			_expect(grid.cell_of(player) in fight.steps(), "casa dourada livre")
			_expect(await _calm_until(func() -> bool: return not fight.is_shielded(), 10.0), "casas douradas abrem o escudo")
			_expect(fight.alive() == 2, "guardas ainda de pé")
			_expect(await _calm_until(func() -> bool: return fight.is_shielded(), 12.0), "o escudo volta depois")
		_slay(fight.minions)
		_expect(await _calm_until(func() -> bool: return not fight.is_shielded(), 3.0), "fase %d: sem guardas, o escudo abre" % n)
		await _calm(11.0)
		_expect(not fight.is_shielded(), "fase %d: e continua aberto" % n)
		var before: int = boss.stats.hp
		boss.stats.take_damage(1 if n < 2 else 999999, player)
		_expect(boss.stats.hp < before, "fase %d: o chefe perde vida" % n)
		if n < 2:
			boss.stats.hp = int(boss.stats.max_hp * (0.6 if n == 0 else 0.3))
			boss.stats.hp_changed.emit(boss.stats.hp, boss.stats.max_hp)
			await _calm(0.3)
	_expect(await _wait_until(func() -> bool: return log_._state[ID].step > step), "a etapa fechou")

## Espera com o jogador vivo e no lugar.
func _calm(seconds: float) -> void:
	await _calm_until(func() -> bool: return false, seconds)

func _calm_until(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds and not cond.call():
		player.stats.hp = player.stats.max_hp
		await create_timer(0.1).timeout
		t += 0.1
	return cond.call()
