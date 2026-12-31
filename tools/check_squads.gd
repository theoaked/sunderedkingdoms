extends "res://tools/check_build.gd"
## Grupos com papéis (passo 3.4 do plano).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_squads.gd -- --save-path=<tmp>/ [--shots=<pasta>]

const DUNGEONS := ["raizes", "mina", "catacumbas", "forte", "farol", "tumba", "ninho", "cripta_gelo", "wyrm", "coracao", "abismo"]
var Squad: GDScript

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	Squad = load("res://scripts/enemies/squad.gd")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	await _new_game("mage")
	P = _player()
	G = _g("Grid")
	D = P.dodge
	S = P.stats
	_g("WorldManager").load_map_now("overworld")
	await _wait(8)
	paused = false
	_plans()
	await _place(AT)
	for n in get_nodes_in_group("enemy_spawner") + get_nodes_in_group("enemy"):
		if n.global_position.distance_to(P.global_position) < 1500:
			n.queue_free()
	await _wait(3)
	S.max_hp = 100000
	S.hp = 100000
	await _roles()
	await _order()
	_g("GameAudio").stop_all()
	_main.queue_free()
	await _wait(4)
	print("check_squads: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _teams(map: Node) -> Dictionary:
	var out := {}
	for sp: Node in map.find_children("*", "EnemySpawner", true, false):
		if not sp.role.is_empty():
			out.get_or_add(sp.team, []).append(sp.role)
	return out

func _plans() -> void:
	var camps := _teams(_g("WorldManager").get_current_map())
	_check(camps.size() >= 6, "acampamentos com grupos (%d)" % camps.size())
	for id: String in DUNGEONS:
		var map: Node = load("res://scenes/world/world_dg_%s.tscn" % id).instantiate()
		Squad.plan(map, id, true)
		var teams := _teams(map)
		_check(teams.size() >= 2, "%s: %d grupos" % [id, teams.size()])
		_check(teams.values().all(func(r: Array) -> bool:
			return r.size() == 3 and "guard" in r and "shooter" in r and "support" in r), "%s: um de cada papel" % id)
		map.free()

func _member(role: String, id: String, off: Vector2i) -> Node2D:
	var e: Node2D = load("res://scenes/enemies/enemy.tscn").instantiate()
	e.enemy_id = id
	e.level = 16
	e.position = G.cell_to_world(AT + off)
	var s: Node2D = Squad.new()
	s.name = "Squad"
	s.role = role
	s.team = "teste"
	e.add_child(s)
	P.get_parent().add_child(e)
	await _wait(4)
	e.set_physics_process(false)
	return e

func _trio() -> Array:
	return [await _member("guard", "tribal_warrior", Vector2i(3, 0)), await _member("shooter", "tribal_warrior", Vector2i(5, 0)),
		await _member("support", "tribal_shaman", Vector2i(5, 1))]

func _roles() -> void:
	var t := await _trio()
	await _wait(40)
	await _shot("grupo.png")
	_check(t[1].swing == null and t[1].attack_range > 150.0, "atirador ataca de longe")
	_check(absf(t[1].stats.get_mod("damage_reduction_pct") - 0.45) < 0.01, "escudo protege o atirador (%.2f)" % t[1].stats.get_mod("damage_reduction_pct"))
	_check(t[0].stats.get_mod("damage_reduction_pct") == 0.0, "o escudo não protege a si")
	var song: Node2D = t[2].get_node("Squad")
	t[2]._engaged = true
	song._wait = 0.0
	t[1].stats.hp = t[1].stats.max_hp / 2
	var hp: int = t[1].stats.hp
	await create_timer(0.5).timeout
	_check(song.is_singing(), "o suporte prepara o canto")
	await _shot("canto.png")
	await create_timer(1.6).timeout
	_check(t[1].stats.hp >= hp + t[1].stats.max_hp * 0.24, "e cura o mais ferido")
	t[1].stats.hp = t[1].stats.max_hp
	song._wait = 0.0
	await create_timer(1.9).timeout
	_check(t[0].is_rallied() or t[1].is_rallied(), "todos inteiros: fortalece")
	song._wait = 0.0
	await create_timer(0.5).timeout
	t[2].apply_slow(0.05, 1.0)
	await create_timer(0.3).timeout
	_check(not song.is_singing(), "atordoar interrompe o canto")
	t[0].stats.take_damage(100000, P)
	await create_timer(0.6).timeout
	_check(t[1].stats.get_mod("damage_reduction_pct") == 0.0, "sem o escudo acaba a proteção")
	for e in t:
		if is_instance_valid(e):
			e.queue_free()
	await _wait(5)

## A mesma força, em ordens diferentes: quanto tempo o trio aguenta.
func _order() -> void:
	var took := {}
	for order in [[2, 0, 1], [1, 2, 0]]:
		var t := await _trio()
		t[2]._engaged = true
		t[2].get_node("Squad")._wait = 2.0
		var hit := roundi(t[1].stats.max_hp * 0.055)
		var steps := 0
		for i: int in order:
			while is_instance_valid(t[i]) and not t[i].stats.is_dead and steps < 220:
				t[i].stats.take_damage(t[i].stats.past_defense(hit), P)
				steps += 1
				await create_timer(0.12).timeout
		took[order] = steps
		for e in t:
			if is_instance_valid(e):
				e.queue_free()
		await _wait(5)
	print("  golpes: ", took)
	_check(took[[2, 0, 1]] * 1.15 < took[[1, 2, 0]], "derrubar o suporte primeiro sai mais barato (%s)" % took)
