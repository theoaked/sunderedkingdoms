extends "res://tools/check_menu_v8.gd"
## Golpe em três tempos, avisos no chão, esquiva e registro de luta, na Cripta.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_swing.gd -- --save-path=<tmp>/
##
## Com janela e `--shots=<pasta>/`, fotografa o aviso, a esquiva e a barra.

## Ainda batem na hora: os chefes dos finais, que têm luta própria.
const FINALES := ["final_escudo_palacio", "final_trinchante", "final_padeira_palha", "silvo_mestre_caes",
	"cervo_sete_invernos", "vigilia_osso", "batedor_amanha", "porto_corretor_mortos", "porto_pratico_sal", "bolsa_fichas"]
var P: Node2D
var G: Node
var D: Node2D
var Marks: GDScript

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_swing: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	Marks = load("res://scripts/combat/ground_warnings.gd")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_check_data()
	await _new_game("knight")
	_unpause()
	P = _player()
	G = _g("Grid")
	D = P.dodge
	_g("WorldManager").load_map_now("crypt")
	await _wait(20)
	for s in get_nodes_in_group("enemy_spawner"):
		s.queue_free()
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await _wait(5)
	P.stats.max_hp = 5000
	P.stats.hp = 5000
	await _light()
	await _heavy()
	await _areas()
	await _cancel()
	await _boss_stun()
	await _roll()
	await _perfect()
	await _mouse()
	await _fury()
	_check_log()
	print("check_swing: %d ok, %d falha(s)" % [_oks, _fails.size()])
	Engine.time_scale = 1.0
	quit(0 if _fails.is_empty() else 1)

func _check_data() -> void:
	var mobs: Node = _g("MobDB")
	for id: String in mobs._mobs:
		var mob = mobs._mobs[id]
		if not mob is Dictionary or not mob.has("max_hp"):
			continue
		var swing: Dictionary = mob.get("swing", {})
		if mob.has("ranged") or id in FINALES:
			_check(swing.is_empty(), id + " sem golpe preparado")
			continue
		_check(float(swing.get("windup", 0)) >= 0.4 and float(swing.get("heavy", {}).get("windup", 0)) >= 0.8, id + " avisa antes de bater")
	var debug: GDScript = load("res://scripts/globals/debug_mode.gd")
	var none := PackedStringArray()
	_check(debug.allowed(false, none), "modo de teste no editor")
	_check(not debug.allowed(true, none), "sem modo de teste no jogo exportado")
	_check(debug.allowed(true, PackedStringArray(["--test-mode"])), "argumento liga o modo de teste")

## Espaço aberto: quadrado de 7 × 7 livre em volta.
func _arena() -> Vector2i:
	for r in 60:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r:
					continue
				var c: Vector2i = P.get_cell() + Vector2i(x, y)
				var free := true
				for dy in range(-3, 4):
					for dx in range(-3, 4):
						free = free and G.is_walkable(c + Vector2i(dx, dy))
				if free:
					return c
	_check(false, "há espaço na Cripta")
	return P.get_cell()

func _place(cell: Vector2i) -> void:
	P.global_position = G.cell_to_world(cell)
	P.grid_sync()
	await _wait(2)

func _foe(id: String, cell: Vector2i) -> Node2D:
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", id)
	e.position = G.cell_to_world(cell)
	_main.get_node("World").add_child(e)
	await _wait(2)
	e.stats.max_hp = 100000
	e.stats.hp = 100000
	return e

func _until(done: Callable, seconds := 6.0) -> bool:
	var left := seconds
	while left > 0.0 and not done.call():
		await physics_frame
		left -= 1.0 / Engine.physics_ticks_per_second
	return done.call()

func _act(action: String, down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = down
	Input.parse_input_event(ev)
	await process_frame

## Põe o próximo golpe como pesado e espera ele começar.
func _next_heavy(e: Node2D) -> void:
	await _until(func() -> bool: return not e.swing.busy())
	e.swing._count = 99
	e._attack_cd = 0.0
	_check(await _until(func() -> bool: return e.swing.is_winding_up() and e.swing.is_heavy()), "golpe pesado começa")

func _light() -> void:
	var at := _arena()
	await _place(at)
	var e := await _foe("skeleton", at + Vector2i(1, 0))
	var hp: int = P.stats.hp
	_check(await _until(func() -> bool: return e.swing.is_winding_up()), "o esqueleto prepara o golpe")
	_check(P.stats.hp == hp and not e.swing.is_heavy(), "preparar não fere")
	_check(Marks.time_left(self, at) == INF, "golpe leve não marca o chão")
	_check(D.threat() <= 0.5, "o golpe leve conta como ameaça")
	var early := false
	while e.swing.is_winding_up():
		early = early or P.stats.hp < hp
		await physics_frame
	_check(not early and P.stats.hp < hp, "a vida só cai no fim da preparação")
	e._crit_chance = 0.0
	# Um passo não basta: a criatura avança junto.
	_check(await _light_after(e, at, func() -> void: await _tap("move_left", 0.05)) > 0, "um passo não evita o golpe leve")
	_check(G.cell_distance(e.get_cell(), P.get_cell()) == 1, "a criatura avançou")
	_check(await _light_after(e, at, func() -> void: await _tap("move_left", 0.3)) == 0, "dois passos evitam")
	D.reset()
	_check(await _light_after(e, at, func() -> void: D.start()) == 0, "esquivar evita, mesmo cedo")
	_check(await _light_after(e, at, func() -> void:
		e.apply_slow(0.5, 0.6)
		await _tap("move_left", 0.05)) == 0, "lenta, a criatura não avança")
	e.queue_free()
	await _wait(3)

func _tap(action: String, seconds: float) -> void:
	await _act(action, true)
	await create_timer(seconds).timeout
	await _act(action, false)

## Vida perdida num golpe leve enquanto o jogador faz `move`. Os dois voltam
## para o lugar antes.
func _light_after(e: Node2D, at: Vector2i, move: Callable) -> int:
	await _until(func() -> bool: return not e.swing.busy() and not e.is_moving() and not P.is_moving() and not P.is_dashing())
	e._attack_cd = 9.0
	await _place(at)
	e.global_position = G.cell_to_world(at + Vector2i(1, 0))
	await _wait(3)
	e.swing._count = 0
	e._attack_cd = 0.0
	await _until(func() -> bool: return e.swing.is_winding_up())
	var hp: int = P.stats.hp
	move.call()
	await _until(func() -> bool: return not e.swing.is_winding_up())
	return hp - P.stats.hp

func _heavy() -> void:
	var at := _arena()
	await _place(at)
	var e := await _foe("skeleton", at + Vector2i(1, 0))
	await _next_heavy(e)
	var cells: Array = e.swing._mark.cells
	_check(at in cells and cells.size() == 6 and at + Vector2i(-1, 0) in cells, "marca duas fileiras à frente (%s)" % [cells])
	_check(is_equal_approx(e.swing._mark.delay, 0.9) and Marks.time_left(self, at) <= 0.9, "o aviso dura o tempo dos dados")
	await create_timer(0.35).timeout
	await _shot("aviso.png")
	var hp: int = P.stats.hp
	e._crit_chance = 0.0
	await _until(func() -> bool: return not e.swing.is_winding_up())
	_check(hp - P.stats.hp == P.stats.mitigate(roundi(e.attack_damage * 2.0)), "o pesado tira o dobro (%d)" % (hp - P.stats.hp))
	_check(Marks.time_left(self, at) == INF, "a marca some com o golpe")
	var cell: Vector2i = e.get_cell()
	await _place(at + Vector2i(-3, 0))
	await create_timer(0.5).timeout
	_check(e.swing.busy() and e.get_cell() == cell, "recupera parado")
	await _place(at)
	await _next_heavy(e)
	hp = P.stats.hp
	await create_timer(0.35).timeout
	await _tap("move_left", 0.3)
	await _until(func() -> bool: return not e.swing.is_winding_up())
	_check(P.stats.hp == hp, "sair da marca andando evita o pesado, com 0,35 s para reagir")
	# Começar a sair no último instante não basta: vale onde o corpo está.
	await _until(func() -> bool: return not e.swing.busy() and not e.is_moving())
	e._attack_cd = 9.0
	await _place(e.get_cell() + Vector2i(-2, 0))
	e.swing._count = 99
	e._target = P
	e.swing.start(P)
	e.swing._mark.cells = [P.get_cell()]
	await _until(func() -> bool: return Marks.time_left(self, P.get_cell()) <= 0.06)
	hp = P.stats.hp
	await _tap("move_left", 0.02)
	await _until(func() -> bool: return not e.swing.is_winding_up())
	_check(P.stats.hp < hp, "passo no último instante não salva do pesado")
	e.queue_free()
	await _wait(3)
	_check(get_nodes_in_group(Marks.GROUP).is_empty(), "sem criatura, sem marcas")

## Cada tipo de criatura marca um desenho diferente.
func _areas() -> void:
	var at := _arena()
	for row: Array in [["wolf", 3], ["troll", 8], ["spider", 1], ["orc", 6]]:
		await _place(at)
		var e := await _foe(row[0], at + Vector2i(1, 0))
		await _next_heavy(e)
		var cells: Array = e.swing._mark.cells
		_check(at in cells and cells.size() == row[1], "%s marca %d célula(s) (%s)" % [row[0], row[1], cells])
		if row[0] == "wolf":
			_check(cells == [at, at + Vector2i(-1, 0), at + Vector2i(-2, 0)], "o lobo ataca em linha reta")
		# Em quadros de física: com o computador cheio, o relógio corre na frente da luta.
		for i in 33:
			await physics_frame
		await _shot("area_%s.png" % row[0])
		# Os golpes leves de antes podem ter deixado sangramento.
		P.ailments.clear()
		var hp: int = P.stats.hp
		D.reset()
		_check(D.start(), "%s: esquiva" % row[0])
		await _until(func() -> bool: return not e.swing.is_winding_up())
		_check(P.stats.hp >= hp, "%s: esquivar evita o pesado" % row[0])
		e.queue_free()
		await _wait(3)
	D.reset()

## Atordoar em sequência não deixa o chefe sem atacar.
func _boss_stun() -> void:
	var at := _arena()
	await _place(at)
	var util: GDScript = load("res://scripts/abilities/ability_util.gd")
	var e := await _foe("skeleton_warrior", at + Vector2i(1, 0))
	util.stun(e, 0.3)
	_check(e.is_stunned(), "o primeiro atordoamento pega no chefe")
	await create_timer(0.5).timeout
	await _next_heavy(e)
	util.stun(e, 0.3)
	_check(not e.is_stunned() and e.swing.is_winding_up(), "o segundo, logo depois, só o deixa lento")
	e.queue_free()
	await _wait(3)

func _cancel() -> void:
	var at := _arena()
	await _place(at)
	var util: GDScript = load("res://scripts/abilities/ability_util.gd")
	var e := await _foe("skeleton", at + Vector2i(1, 0))
	await _next_heavy(e)
	var hp: int = P.stats.hp
	util.stun(e, 1.0)
	_check(not e.swing.busy() and Marks.time_left(self, at) == INF, "atordoar cancela o golpe e a marca")
	e._attack_cd = 0.0
	await create_timer(0.7).timeout
	_check(P.stats.hp == hp and not e.swing.busy(), "atordoado não ataca")
	_check(e.get_node("Visual").modulate == Color.WHITE, "a cor volta ao normal")
	await create_timer(0.5).timeout
	await _next_heavy(e)
	e.disengage()
	_check(Marks.time_left(self, at) == INF, "voltar para casa cancela")
	await _next_heavy(e)
	hp = P.stats.hp
	e.stats.take_damage(9999999, P)
	_check(Marks.time_left(self, at) == INF, "morrer cancela")
	await create_timer(0.8).timeout
	_check(P.stats.hp == hp, "morto não bate")

func _roll() -> void:
	var at := _arena()
	await _place(at)
	D.reset()
	P.stats.stamina = 40.0
	await _act("move_left", true)
	await _act("move_left", false)
	await _until(func() -> bool: return not P.is_moving())
	await _place(at)
	D.reset()
	P.stats.stamina = 40.0
	await _act("move_up", true)
	await _key(KEY_SPACE)
	await _act("move_up", false)
	_check(P.is_rolling() and P.stats.invulnerable, "Espaço rola, sem levar dano")
	_check(P.stats.stamina < 32.0, "gasta vigor (%.0f)" % P.stats.stamina)
	await _until(func() -> bool: return not P.is_dashing() and not P.is_moving())
	_check(P.get_cell().y <= at.y - 2 and not P.stats.invulnerable, "anda dois passos e volta ao normal (%s -> %s)" % [at, P.get_cell()])
	_check(D.cooldown_left() > 0.3 and D.cooldown_left() <= 1.0 and not D.start(), "recarga curta (%.2f)" % D.cooldown_left())
	var bar: Node = _main.find_child("SpellBar", true, false)
	_check(bar._dodge_panel != null and "Espaço" in bar._dodge_panel.tooltip_text, "a barra mostra a esquiva")
	await _shot("barra.png")
	D.reset()
	P.stats.stamina = 0.0
	await _pad(JOY_BUTTON_B)
	_check(D.cooldown_left() > 2.0, "B rola mesmo sem vigor, com recarga maior")
	await _until(func() -> bool: return not P.is_dashing() and not P.is_moving())
	# Parado, afasta-se de quem está à frente.
	await _place(at)
	D.reset()
	var e := await _foe("skeleton", at + Vector2i(1, 0))
	e.set_physics_process(false)
	P._set_lock_target(e)
	D.start()
	await _until(func() -> bool: return not P.is_dashing() and not P.is_moving())
	_check(P.get_cell() == at + Vector2i(-2, 0), "parado, rola para longe do alvo (%s)" % [P.get_cell() - at])
	# Andando contra o alvo, sai de lado em vez de ficar parado.
	await _place(at)
	D.reset()
	await _act("move_right", true)
	_check(D.start(), "contra o alvo ainda rola")
	await _act("move_right", false)
	await _until(func() -> bool: return not P.is_dashing() and not P.is_moving())
	_check(P.get_cell().x == at.x and absi(P.get_cell().y - at.y) == 2, "de lado (%s)" % [P.get_cell() - at])
	P.release_target_lock()
	e.queue_free()
	# Fechar um painel com Espaço ou B não rola.
	D.reset()
	paused = true
	await _wait(2)
	paused = false
	_check(not D.start(), "o botão que fecha um painel não rola")
	for action in InputMap.get_actions():
		if action != "dodge" and not String(action).begins_with("ui_"):
			for ev in InputMap.action_get_events(action):
				_check(not (ev is InputEventKey and ev.physical_keycode == KEY_SPACE) and not (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_B), "%s não usa os botões da esquiva" % action)
	await _wait(3)

func _perfect() -> void:
	var at := _arena()
	await _place(at)
	var options: Node = _g("GameOptions")
	var fx: GDScript = load("res://scripts/combat/item_effects.gd")
	var e := await _foe("skeleton", at + Vector2i(1, 0))
	# Cedo demais: escapa, sem prêmio.
	D.reset()
	await _next_heavy(e)
	var hp: int = P.stats.hp
	D.start()
	_check(D.bonus_left() == 0.0, "cedo não é perfeita")
	await _until(func() -> bool: return not e.swing.is_winding_up())
	_check(P.stats.hp == hp, "rolar evita o pesado")
	for freeze: bool in [true, false]:
		options.impact = freeze
		await _place(at)
		D.reset()
		P.stats.max_stamina = 100.0
		P.stats.stamina = 50.0
		await _next_heavy(e)
		await _until(func() -> bool: return Marks.time_left(self, at) <= D.PERFECT)
		var before: float = P.stats.stamina
		_check(D.start() and D.bonus_left() > 0.0, "no fim do aviso é perfeita")
		_check(P.stats.stamina >= before and D.cooldown_left() == 0.0, "não custa vigor nem recarga")
		_check((Engine.time_scale < 1.0) == freeze, "pausa curta só com a opção ligada")
		await process_frame
		await _shot("perfeita_%s.png" % freeze)
		await create_timer(0.3, true, false, true).timeout
		_check(is_equal_approx(Engine.time_scale, 1.0), "o ritmo volta ao normal")
		_check(P.stats.hp == hp, "sem dano")
	options.impact = true
	e.set_physics_process(false)
	e.swing.cancel()
	_check(D.boost(P, 100) == 150 and D.boost(P, 100) == 150, "o próximo golpe sai 50% mais forte, em todos os alvos")
	await physics_frame
	await physics_frame
	_check(D.boost(P, 100) == 100, "só o próximo")
	D._bonus = 0.05
	await create_timer(0.1).timeout
	_check(D.boost(P, 100) == 100, "o bônus acaba com o tempo")
	D._bonus = 1.0
	var life: int = e.stats.hp
	fx.deal_hit(P, e, 1000, {"direct": false, "crit": false})
	var plain: int = life - e.stats.hp
	life = e.stats.hp
	_check(D.bonus_left() > 0.0, "dano periódico não gasta o bônus")
	fx.deal_hit(P, e, 1000, {"crit": false})
	_check(life - e.stats.hp >= roundi(plain * 1.45), "golpe de verdade usa o bônus (%d -> %d)" % [plain, life - e.stats.hp])
	e.queue_free()
	await _wait(3)

## No modo de andar com o mouse a perseguição não entra no aviso.
func _mouse() -> void:
	var at := _arena()
	await _place(at + Vector2i(-3, 0))
	var e := await _foe("skeleton", at + Vector2i(1, 0))
	e.set_physics_process(false)
	_g("GameOptions").click_move = true
	P._aim_source = P.AimSource.MOUSE
	P.click_move._enemy = e
	var marks: Node2D = Marks.new()
	_main.get_node("World").add_child(marks)
	var cells: Array = []
	for y in range(-3, 4):
		cells.append(at + Vector2i(-1, y))
		cells.append(at + Vector2i(0, y))
	marks.add(cells, 60.0)
	await create_timer(1.6).timeout
	_check(P.get_cell().x == at.x - 2 and P.click_move.active(), "espera fora do aviso (%s)" % [P.get_cell() - at])
	marks.clear()
	_check(await _until(func() -> bool: return G.cell_distance(P.get_cell(), G.cell_of(e)) == 1, 3.0), "aviso acabou, volta a perseguir (%s)" % [P.get_cell() - at])
	P.click_move.cancel()
	_g("GameOptions").click_move = false
	marks.queue_free()
	e.queue_free()
	await _wait(3)

## Na fúria o chefe bate mais vezes, mas a preparação não encolhe.
func _fury() -> void:
	var at := _arena()
	await _place(at)
	var e := await _foe("skeleton_warrior", at + Vector2i(1, 0))
	e.attack_cooldown *= 0.6
	var shortest := INF
	var heavy := 0
	for i in 4:
		await _until(func() -> bool: return e.swing.is_winding_up())
		heavy += int(e.swing.is_heavy())
		var t := 0.0
		while e.swing.is_winding_up():
			await physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
		shortest = minf(shortest, t)
	_check(shortest >= 0.5, "na fúria ainda avisa (%.2f s)" % shortest)
	_check(heavy == 1, "um pesado a cada três golpes (%d em 4)" % heavy)
	e.stats.take_damage(9999999, P)
	await create_timer(0.5).timeout

func _check_log() -> void:
	var log: Node = P.get_node_or_null("FightLog")
	_check(log != null, "registro ligado no modo de teste")
	log._close("teste")
	_check(not log.rows.is_empty() and FileAccess.file_exists(log.path), "grava %s" % log.path)
	var total := {}
	for row: Dictionary in log.rows:
		for key in ["golpes_levados", "golpes_evitados", "esquivas", "perfeitas", "pesados_levados", "abates"]:
			total[key] = int(total.get(key, 0)) + int(row[key])
	print("  registro: ", total)
	_check(total.golpes_levados > 0 and total.golpes_evitados > 0 and total.perfeitas >= 2 and total.pesados_levados > 0 and total.abates == 2, "conta o que aconteceu (%s)" % total)
	# Sair no meio da luta não perde a linha.
	var before: int = log.rows.size()
	P.triggers._combat = 5.0
	log._add("golpes_levados")
	P.remove_child(log)
	_check(log.rows.size() == before + 1 and log.rows[-1].ataque == P.spell_caster.get_primary(), "sair registra a luta em andamento")
	log.free()
