extends "res://tools/check_swing.gd"
## Golpes que alcançam (EnemySwing.try_reach): investida, salto e puxão, em campo aberto.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_reach.gd -- --save-path=<tmp>/ [--shots=<pasta>]

const AT := Vector2i(31, 52)
const FEET := {"wolf": "charge", "wild_boar": "charge", "spider": "pounce", "troll": "pull", "mummy": "pull"}

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	Marks = load("res://scripts/combat/ground_warnings.gd")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	await _new_game("knight")
	P = _player()
	G = _g("Grid")
	D = P.dodge
	_g("WorldManager").load_map_now("overworld")
	await _wait(8)
	paused = false
	await _place(AT)
	for n in get_nodes_in_group("enemy_spawner") + get_nodes_in_group("enemy"):
		if n.global_position.distance_to(P.global_position) < 1500:
			n.queue_free()
	await _wait(3)
	P.stats.max_hp = 100000
	P.stats.hp = 100000
	_check_styles()
	for id: String in FEET:
		await _one(id)
	await _limits()
	await _stun()
	await _run_away()
	await _sniped()
	_g("GameAudio").stop_all()
	_main.queue_free()
	await _wait(4)
	print("check_reach: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

## Ferido de fora do raio de percepção: vem atrás em vez de ficar parado.
func _sniped() -> void:
	for id: String in ["wolf", "skeleton"]:
		var e := await _wild(id, Vector2i(3, 0))
		e.set_physics_process(false)
		await _place(AT)
		e._mover.teleport(G.cell_to_world(AT + Vector2i(11, 0)))
		e.disengage()
		e.set_physics_process(true)
		await _wait(20)
		var before: float = e.global_position.distance_to(P.global_position)
		_check(before > e.aggro_range and not e._engaged, "%s: de longe não percebe" % id)
		e.stats.take_damage(1, P)
		await _wait(60)
		_check(e.global_position.distance_to(P.global_position) < before - 32.0, "%s: ferido de longe, persegue" % id)
		e.queue_free()
		await _wait(3)

func _check_styles() -> void:
	var biomes := {"forest": ["spider", "wolf", "blighted_treant"], "plains": ["plains_wolf", "wild_boar", "troll"],
		"desert": ["jackal", "sand_spider", "mummy"], "snow": ["snow_wolf", "frost_spider", "yeti"], "cataclysm": ["hellhound", "magma_golem"]}
	for b: String in biomes:
		for id: String in biomes[b]:
			var far: Dictionary = _g("MobDB").get_mob(id).get("reach", {})
			_check(not far.is_empty() and float(far.windup) >= 0.8 and int(far.max) <= 6, "%s: %s alcança e avisa" % [b, id])

func _wild(id: String, off: Vector2i) -> Node2D:
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", id)
	var map: Node2D = _g("WorldManager").get_current_map()
	e.position = map.to_local(G.cell_to_world(AT + off))
	map.add_child(e)
	await _wait(2)
	e.stats.max_hp = 1000000
	e.stats.hp = 1000000
	e._crit_chance = 0.0
	e._on_hit = []
	e.provoke(P)
	return e

## Volta os dois ao lugar e espera o golpe que alcança começar.
func _again(e: Node2D, off: Vector2i) -> bool:
	await _until(func() -> bool: return not e.swing.busy() and not e.is_moving() and not P.is_moving() and not P.is_dashing())
	e._attack_cd = 9.0
	e.set_physics_process(false)
	await _place(AT)
	e._mover.teleport(G.cell_to_world(AT + off))
	e.swing._reach_cd = 0.0
	e.swing._last_reach = -INF
	e._attack_cd = 0.0
	D.reset()
	# O sangramento do golpe anterior não pode contar como dano deste.
	load("res://scripts/combat/states.gd").clear(P)
	e.set_physics_process(true)
	return await _until(func() -> bool: return e.swing.is_reaching() and e.swing.is_winding_up(), 2.0)

func _one(id: String) -> void:
	var off := Vector2i(4, 0)
	await _place(AT)
	var e := await _wild(id, off)
	_check(await _again(e, off), id + ": começa de longe")
	var cells: Array = e.swing._mark.cells
	_check(AT in cells, "%s: marca onde o jogador está (%s)" % [id, cells])
	var hp: int = P.stats.hp
	await create_timer(0.45).timeout
	await _shot("%s_aviso.png" % id)
	await _until(func() -> bool: return e.swing._windup < 0.12)
	await _shot("%s_meio.png" % id)
	_check(P.stats.hp == hp, id + ": não fere antes do fim")
	await _until(func() -> bool: return not e.swing.is_winding_up())
	await _shot("%s_fim.png" % id)
	_check(P.stats.hp < hp, id + ": parado, acerta")
	await _until(func() -> bool: return not P.is_dashing() and not P.is_moving())
	var gap: int = G.cell_distance(P.get_cell(), G.world_to_cell(e.global_position))
	_check(gap == 1 or id == "wild_boar" and gap == 2, "%s: termina ao lado do alvo (%d)" % [id, gap])
	_check(FEET[id] != "pull" or P.get_cell().x >= AT.x + 2, id + ": só o puxão arrasta o jogador")
	# Reagir em 0,35 s e sair andando para o lado.
	_check(await _again(e, off), id + ": de novo")
	hp = P.stats.hp
	await create_timer(0.3).timeout
	await _tap("move_up", 0.4 if FEET[id] == "pounce" else 0.2)
	await _until(func() -> bool: return not e.swing.is_winding_up())
	_check(P.stats.hp == hp, id + ": sair de lado andando evita")
	_check(e.swing._recover >= 1.1, "%s: quem erra fica exposto (%.1f s)" % [id, e.swing._recover])
	# Esquiva perfeita no fim.
	_check(await _again(e, off), id + ": mais uma")
	hp = P.stats.hp
	await _until(func() -> bool: return D.threat() < 0.12)
	_check(D.start() and D.bonus_left() > 0.0, id + ": a esquiva perfeita vale")
	await _until(func() -> bool: return not e.swing.is_winding_up())
	await _until(func() -> bool: return not P.is_dashing() and not P.is_moving())
	_check(P.stats.hp == hp and G.cell_distance(P.get_cell(), AT) <= 2, id + ": esquivou sem dano nem arrasto")
	e.queue_free()
	await _wait(3)

func _limits() -> void:
	await _place(AT)
	var e := await _wild("wolf", Vector2i(0, 6))
	e.set_physics_process(false)
	e.swing._last_reach = -INF
	e.swing._reach_cd = 0.0
	_check(not e.swing.try_reach(P), "não começa fora da tela mais fechada")
	e.queue_free()
	await _wait(3)
	var a := await _wild("wolf", Vector2i(4, 0))
	var b := await _wild("wolf", Vector2i(-4, 0))
	for w in [a, b]:
		w.set_physics_process(false)
		w.swing._reach_cd = 0.0
	a.swing._last_reach = -INF
	_check(a.swing.try_reach(P) and not b.swing.try_reach(P), "o bando não investe todo ao mesmo tempo")
	a.queue_free()
	b.queue_free()
	await _wait(3)

func _stun() -> void:
	await _place(AT)
	var e := await _wild("wolf", Vector2i(5, 0))
	await _again(e, Vector2i(5, 0))
	await _until(func() -> bool: return e.swing.is_flying())
	load("res://scripts/abilities/ability_util.gd").stun(e, 0.5)
	await _wait(3)
	_check(not e.swing.is_flying() and Marks.time_left(self, AT) == INF, "atordoar no ar cancela")
	_check(e.is_moving() or G.is_centered(e.global_position), "e a criatura volta para a grade")
	await _again(e, Vector2i(5, 0))
	await _until(func() -> bool: return e.swing.is_flying())
	e.stats.take_damage(99999999, P)
	await create_timer(1.2).timeout
	_check(not is_instance_valid(e) or e._dying, "morrer no ar não trava")
	await _wait(3)

## Fugir em círculos por 20 s: antes ninguém alcançava; agora há golpes, e dá para escapar deles.
func _run_away() -> void:
	await _place(AT)
	var wolves: Array = []
	for off in [Vector2i(4, 1), Vector2i(-4, 1)]:
		wolves.append(await _wild("wolf", off))
	var seen := {"n": 0}
	var hp: int = P.stats.hp
	var legs := ["move_right", "move_up", "move_left", "move_down"]
	Engine.time_scale = 3.0
	for i in 16:
		var before: float = wolves[0].swing._last_reach
		await _tap(legs[i % 4], 1.2)
		if wolves[0].swing._last_reach != before:
			seen.n += 1
	Engine.time_scale = 1.0
	_check(seen.n >= 3, "fugir em círculos não basta (%d investidas em 19 s)" % seen.n)
	print("  dano fugindo sem reagir: %d" % (hp - P.stats.hp))
	for w in wolves:
		w.queue_free()
	await _wait(3)
