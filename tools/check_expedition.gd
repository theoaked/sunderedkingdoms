extends "res://tools/check_build.gd"
## Altares, aposta da expedição, nova tentativa e barra do quase (4.2, 4.3, 4.5
## e 5.2 do plano).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_expedition.gd -- --save-path=<tmp>/ [--shots=<pasta>]

const MAPS := ["crypt", "cave", "dg_raizes", "dg_mina", "dg_catacumbas", "dg_forte", "dg_farol", "dg_tumba", "dg_ninho", "dg_cripta_gelo", "dg_wyrm", "dg_coracao", "dg_abismo"]
var W: Node
var Pace: GDScript
var Choice: GDScript

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	W = _g("WorldManager")
	Pace = load("res://scripts/world/dungeon_pace.gd")
	Choice = load("res://scenes/ui/choice_panel.gd")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	await _new_game("mage")
	P = _player()
	G = _g("Grid")
	S = P.stats
	paused = false
	for id: String in MAPS:
		await _layout(id)
	await _bet()
	await _retry()
	_g("GameAudio").stop_all()
	_main.queue_free()
	await _wait(4)
	print("check_expedition: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _steps(a: Vector2i, b: Vector2i) -> int:
	var p: Array = G.find_path(a, b, null, true)
	return p.size() if not p.is_empty() else 9999

func _layout(id: String) -> void:
	W.load_map_now(id)
	await _wait(4)
	paused = false
	var pace: Node = Pace.here(self)
	_check(pace != null and pace.altars.size() >= 1, "%s tem altar" % id)
	if pace == null:
		return
	var start: Vector2i = G.cell_of(P)
	for a: Node2D in pace.altars:
		var c: Vector2i = G.world_to_cell(a.global_position)
		_check(G.is_walkable(c) and _steps(start, c) < 9999, "%s: chega-se ao altar %d" % [id, a.index + 1])
	var map: Node = W.get_current_map()
	var boss: Node = map.get_node(String(pace.plan.boss))
	var last: Vector2i = G.world_to_cell(pace.altars.back().global_position)
	var walk := _steps(last, G.world_to_cell(boss.global_position))
	_check(walk <= 40, "%s: do último altar ao chefe, %d passos" % [id, walk])
	var champs: Array = map.find_children("*", "EnemySpawner", true, false).filter(func(s: Node) -> bool: return s.champion)
	_check(champs.size() == 1 and champs[0].get_current().rank == "elite" and champs[0].get_current().xp_reward > 0, "%s tem um campeão" % id)
	var near: Array = map.find_children("*", "EnemySpawner", true, false).filter(func(s: Node) -> bool:
		return s.get_rank() != "boss" and _steps(start, G.world_to_cell(s.global_position)) <= 5)
	_check(near.is_empty(), "%s: entrada calma (%d criaturas coladas)" % [id, near.size()])

func _kill(n: int, xp: int) -> void:
	var pace: Node = Pace.here(self)
	for i in n:
		var e: Node = W.get_current_map().find_children("*", "EnemySpawner", true, false)[0].get_current()
		pace._on_killed(e, xp)

func _bet() -> void:
	W.load_map_now("overworld")
	await _wait(4)
	W.load_map_now("dg_forte")
	await _wait(6)
	paused = false
	for e in get_nodes_in_group("enemy"):
		e.set_physics_process(false)
	var pace: Node = Pace.here(self)
	_check(pace.state().is_empty(), "entra sem nada em jogo")
	pace.altars[0].interact(P)
	_check(Choice.current(self) == null, "sem abates o altar não oferece nada")
	_kill(10, 100)
	_check(pace.prize(1.0).xp == 1000 and pace.prize(1.0).gold > 0, "conta XP e ouro dos abates (%s)" % pace.prize(1.0))
	await _step_to(pace.altars[0])
	_check(pace.lit == pace.altars[0], "passar perto acende o altar")
	await _shot("altar.png")
	pace.altars[0].interact(P)
	await _wait(3)
	var panel: Node = Choice.current(self)
	_check(panel != null and paused, "a aposta abre e pausa")
	_check("100 XP" in panel.options[0].title and "200 XP" in panel.options[1].title and "10%" in panel.options[0].text and "20%" in panel.options[1].text, "mostra os dois valores antes (%s)" % [panel.options.map(func(o): return o.title)])
	await create_timer(0.5).timeout
	await _shot("aposta.png")
	panel.choose(1)
	await _wait(2)
	_check(not paused and pace.is_used(0) and is_equal_approx(pace.offer(), 0.2), "seguir dobra a oferta")
	pace.altars[0].interact(P)
	_check(Choice.current(self) == null, "cada altar vale uma vez")
	_check(pace.is_risking(), "o altar usado sabe que há bônus em jogo")
	pace.press_on(1)
	_check(is_equal_approx(pace.offer(), 0.4), "terceiro altar: 40%")
	var saved: Dictionary = _g("GameState").get_flag(Pace.FLAG)
	_check(int(saved.step) == 2 and saved.map == "dg_forte", "a aposta vai no save")
	S.xp = 0
	S.level = 60
	var gold: int = P.get_node("Inventory").gold
	var xp0: int = S.total_xp()
	var want: Dictionary = pace.prize(0.4)
	pace.bank(2)
	_check(S.total_xp() > xp0 and P.get_node("Inventory").gold == gold + want.gold, "guardar paga na hora (+%d)" % (S.total_xp() - xp0))
	_check(pace.prize(1.0).xp == 0 and is_equal_approx(pace.offer(), 0.1), "a conta recomeça")
	_kill(5, 100)
	xp0 = S.total_xp()
	_g("EventBus").boss_defeated.emit("barao_corvo", "dg_forte")
	_check(S.total_xp() > xp0, "vencer o chefe paga sozinho")
	_kill(5, 100)
	pace.press_on(0)
	xp0 = S.total_xp()
	gold = P.get_node("Inventory").gold
	pace._on_died()
	_check(S.total_xp() == xp0 and P.get_node("Inventory").gold == gold and pace.state().is_empty(), "cair perde só o extra")
	_kill(5, 100)
	pace.press_on(0)
	xp0 = S.total_xp()
	W.load_map_now("overworld")
	await _wait(4)
	_check(S.total_xp() > xp0, "sair guarda o que valia")

func _step_to(altar: Node2D) -> void:
	P.global_position = G.cell_to_world(G.nearest_free(G.world_to_cell(altar.global_position) + Vector2i.DOWN, P))
	P._mover.sync()
	await _wait(6)

func _retry() -> void:
	S.level = 35
	S.hp = S.max_hp
	W.load_map_now("dg_forte")
	await _wait(6)
	paused = false
	var pace: Node = Pace.here(self)
	var map: Node = W.get_current_map()
	var sp: Node = map.get_node(String(pace.plan.boss))
	var dead: Node = map.find_children("*", "EnemySpawner", true, false).filter(func(s: Node) -> bool: return s.get_rank() != "boss" and s.get_current() != null)[0]
	dead.get_current().stats.take_damage(999999, P)
	await create_timer(1.5).timeout
	await _step_to(pace.altars.back())
	var boss: Node2D = sp.get_current()
	P.global_position = G.cell_to_world(G.nearest_free(G.cell_of(boss) + Vector2i(3, 0), P))
	P._mover.sync()
	boss._engaged = true
	boss.stats.hp = int(boss.stats.max_hp * 0.12)
	S.invulnerable = false
	S.take_damage(9999999, boss)
	var screen: Node = get_first_node_in_group("death_screen")
	_check(screen.is_open() and screen.summary.boss.left == 12, "a tela mostra a vida que faltava (%s)" % screen.summary.boss)
	_check(screen.summary.altar and screen.retry_button != null, "há o botão de tentar de novo")
	var t0 := Time.get_ticks_msec()
	await create_timer(0.4).timeout
	screen.skip()
	await _wait(2)
	_check(not screen.retry_button.disabled and screen.retry_button.has_focus(), "a queda se pula, e o foco vai para tentar de novo")
	await _shot("quase.png")
	screen._on_retry_pressed()
	await create_timer(1.2).timeout
	_check(not screen.is_open() and W.current_map_id == "dg_forte" and not S.is_dead, "volta na mesma masmorra")
	print("  da morte ao controle: %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_check(P.global_position.distance_to(pace.altars.back().global_position) < 90, "ao lado do altar")
	_check(boss.stats.hp == boss.stats.max_hp and G.cell_distance(G.cell_of(boss), G.world_to_cell(sp.global_position)) <= 1, "o chefe volta inteiro, no lugar dele")
	_check(dead.get_current() == null, "o que caiu continua caído")
	_check(int(_g("GameState").get_flag("melhor_tentativa_barao_corvo")) == 12, "melhor tentativa guardada")
	boss._engaged = true
	boss.stats.hp = int(boss.stats.max_hp * 0.5)
	P.global_position = boss.global_position + Vector2(64, 0)
	S.take_damage(9999999, boss)
	_check(screen.summary.boss.left == 50 and screen.summary.boss.best == 12 and not screen.summary.boss.record, "a pior tentativa não apaga a melhor")
	screen.revive()
	await _wait(4)
	_check(W.current_map_id == "overworld", "ou renasce no povoado")
	S.take_damage(9999999, null)
	_check(screen.summary.boss.is_empty() and screen.retry_button == null, "longe de chefe não há barra nem botão")
	screen.revive()
