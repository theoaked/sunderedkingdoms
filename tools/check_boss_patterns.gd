extends "res://tools/check_build.gd"
## Golpes próprios dos chefes de masmorra (passo 4.1 do plano).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_boss_patterns.gd -- --save-path=<tmp>/ [--only=<chefe>] [--shots=<pasta>]
##
## Dois jogadores de mentira passam por cada golpe: um parado, que precisa ser
## atingido, e um que só anda (sem esquiva), que precisa conseguir escapar.

var Patterns: GDScript
var _only := ""
var _tau := 0.25

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	Patterns = load("res://scripts/world/boss_patterns.gd")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
		elif a.begins_with("--only="):
			_only = a.substr(7)
	await _new_game("knight")
	P = _player()
	G = _g("Grid")
	D = P.dodge
	S = P.stats
	_g("WorldManager").load_map_now("overworld")
	await _wait(8)
	paused = false
	await _place(AT)
	for n in get_nodes_in_group("enemy_spawner") + get_nodes_in_group("enemy"):
		if n.global_position.distance_to(P.global_position) < 1800:
			n.queue_free()
	await _wait(3)
	_tau = 32.0 / P.get_move_speed() if P.has_method("get_move_speed") else 0.25
	print("  passo do jogador: %.2f s" % _tau)
	S.max_hp = 1000000
	S.hp = S.max_hp
	for id: String in Patterns.PATTERNS:
		if _only.is_empty() or _only == id:
			await _boss(id)
	Engine.time_scale = 1.0
	_g("GameAudio").stop_all()
	_main.queue_free()
	await _wait(4)
	print("check_boss_patterns: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _boss(id: String) -> void:
	var mobs: Node = _g("MobDB")
	_check(not mobs.get_mob(id).get("boss", {}).is_empty(), "%s é chefe" % id)
	Engine.time_scale = 1.0
	for i in 2:
		var hits := {}
		for bot in ["parado", "anda"]:
			await _place(AT)
			var sp: Node2D = load("res://scripts/world/enemy_spawner.gd").new()
			sp.mob_id = id
			sp.fixed_level = 20
			sp.position = G.cell_to_world(AT + Vector2i(4, 0))
			P.get_parent().add_child(sp)
			await _wait(6)
			var e: Node2D = sp.get_current()
			var b: Node = e.get_node("BossBehavior")
			b.config = {}
			await _wait(3)
			var pat: Node2D = b.patterns
			if pat == null:
				_check(false, "%s sem golpes" % id)
				return
			e.set_physics_process(false)
			pat.set_physics_process(false)
			Engine.time_scale = 2.0
			seed(7)
			# Tiros comuns dados antes de o chefe parar não contam.
			for shot_node in P.get_parent().find_children("*", "Projectile", true, false):
				shot_node.queue_free()
			pat.play(i)
			var name: String = pat.current
			S.hp = S.max_hp
			var step := 0.0
			var warned := 0.0
			var shot: bool = bot != "parado"
			var time := 0.0
			var last: int = S.hp
			var took := 0
			while pat.current != "" and time < 12.0:
				await physics_frame
				var dt := 1.0 / Engine.physics_ticks_per_second
				time += dt
				e.set_physics_process(false)
				pat._physics_process(dt)
				e.set_physics_process(false)
				if S.hp < last:
					took += 1
					last = S.hp
				for w: Dictionary in pat._marks.items:
					if w.power > 0.0 or w.opts.has("landed"):
						warned = w.delay if warned == 0.0 else minf(warned, w.delay)
				if not shot and not _shots.is_empty() and time > 0.9:
					shot = true
					await _shot("%s_%d.png" % [id, i + 1])
				step += dt
				if bot == "anda" and step >= _tau and not P.is_dashing():
					step = 0.0
					var to := _escape(pat)
					if to != G.cell_of(P):
						P.global_position = G.cell_to_world(to)
						P._mover.sync()
			hits[bot] = took
			_check(pat.current == "", "%s / %s acaba (%.1f s)" % [id, name, time])
			_check(warned >= 0.7, "%s / %s avisa %.2f s antes" % [id, name, warned])
			_check(e.modulate.a == 1.0 and not e.stats.invulnerable, "%s / %s: o chefe volta" % [id, name])
			P.ailments.clear()
			sp.queue_free()
			e.queue_free()
			await _wait(4)
		var title: String = Patterns.PATTERNS[id][i]
		_check(hits.parado >= 1, "%s / %s pega quem fica parado (%d)" % [id, title, hits.parado])
		_check(hits.anda == 0, "%s / %s: dá para escapar andando (%d)" % [id, title, hits.anda])

## Próxima célula de quem lê os avisos: a busca anda no tempo, um passo por
## `_tau`, sem pisar onde algo cai naquele instante.
func _escape(pat: Node2D) -> Vector2i:
	var start: Vector2i = G.cell_of(P)
	var danger: Array = pat._marks.items.filter(func(w: Dictionary) -> bool: return w.power > 0.0)
	var burning: Array = pat.hazard_cells()
	var sure: Array = pat._marks.items.filter(func(w: Dictionary) -> bool: return w.power == 0.0 and w.opts.has("landed"))
	var layer := {start: start}
	var best := start
	for k in 9:
		var next := {}
		for c: Vector2i in layer:
			for d in [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				var to: Vector2i = c + d
				if next.has(to) or (d != Vector2i.ZERO and not G.can_enter(to, P)) or to in burning:
					continue
				var bad := false
				for w: Dictionary in danger + sure:
					if w.left > k * _tau - 0.05 and w.left <= (k + 1) * _tau + 0.05 and (to in w.cells or c in w.cells):
						bad = true
						break
				if not bad:
					next[to] = to if k == 0 else layer[c]
		if next.is_empty():
			break
		layer = next
	# Fica se der; senão, o caminho até a célula mais perto.
	if layer.has(start) and layer[start] == start:
		best = start
	else:
		var near := INF
		for c: Vector2i in layer:
			var dist := Vector2(c - start).length()
			if dist < near:
				near = dist
				best = layer[c]
	return best
