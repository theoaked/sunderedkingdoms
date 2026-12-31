extends "res://tools/check_build.gd"
## As três ferramentas (passo 5.5): cada lugar abre com a sua e só com ela, e
## cada uma serve em luta.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_tools.gd -- --save-path=<tmp>/ [--shots=<pasta>]

var Tools: GDScript
var W: Node
var kit: Node

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	Tools = load("res://scripts/world/tools.gd")
	W = _g("WorldManager")
	await _new_game("mage")
	P = _player()
	G = _g("Grid")
	S = P.stats
	kit = P.get_node("ToolKit")
	paused = false
	S.level = 60
	S.set_modifiers({"max_hp": 900})
	S.hp = S.max_hp
	_count()
	await _without()
	for id: String in Tools.IDS:
		Tools.give(id)
	_check(Tools.owned().size() == 3, "três ferramentas")
	var bar: Array = P.get_node("SpellCaster").loadout
	_check(bar.has("tool_hook") and bar.has("tool_lantern"), "habilidades na barra (%s)" % [bar])
	await _places("overworld")
	for id: String in load("res://scripts/world/tool_spots.gd")._data:
		if id != "overworld":
			await _places(id)
	await _fight()
	var saves := _g("SaveSystem")
	_check(saves.save_game(), "salva")
	_g("GameState").quest_flags.clear()
	_check(saves.load_game() and Tools.owned().size() == 3 and P.get_node("SpellCaster").loadout.has("tool_hook"), "ferramentas e barra voltam no save")
	_g("GameAudio").stop_all()
	_main.queue_free()
	await _wait(4)
	print("check_tools: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _count() -> void:
	var by := {"hook": 0, "lantern": 0, "boots": 0}
	var data: Dictionary = load("res://scripts/world/tool_spots.gd")._data
	for id: String in data:
		for info: Dictionary in data[id]:
			by[{"cross": "hook", "raft": "hook", "shortcut": "lantern", "niche": "lantern", "lava": "boots"}[info.kind]] += 1
			if info.kind in ["raft", "niche", "lava"]:
				_check(not W.get_chest(info.id).is_empty(), "%s tem conteúdo" % info.id)
	for id: String in by:
		_check(by[id] >= 3, "%s abre %d lugares" % [id, by[id]])

func _put(cell: Vector2i) -> void:
	P.global_position = G.cell_to_world(cell)
	P.grid_sync()
	await _wait(3)

func _spot(id: String, first := true) -> Node2D:
	var found := get_nodes_in_group("tool_spot").filter(func(s: Node) -> bool: return s.info.id == id)
	return found[0] if first else found[1]

func _clear() -> void:
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await _wait(2)

## Sem ferramenta nada se move, e o jogador fica sabendo o que falta.
func _without() -> void:
	var post := _spot("tool_cross_1")
	await _put(post.at)
	post.interact(P)
	await _wait(3)
	_check(not kit.is_flying() and G.cell_of(P) == post.at, "sem gancho não atravessa")
	_check(not G.can_enter(Vector2i(714, -216) + Vector2i.LEFT, P), "sem botas a lava barra")
	await _shot("mourao.png")

func _places(id: String) -> void:
	if W.current_map_id != id:
		W.load_map_now(id)
		await _wait(6)
	paused = false
	await _clear()
	S.hp = S.max_hp
	for info: Dictionary in load("res://scripts/world/tool_spots.gd").list_of(id):
		var at := "%s (%s)" % [info.id, id]
		match String(info.kind):
			"cross", "raft":
				var a := _spot(info.id)
				await _put(a.at)
				_check(G.cell_of(P) == a.at, at + ": chega ao mourão")
				a.interact(P)
				_check(kit.is_flying() and S.invulnerable, at + ": voa pela corda")
				await create_timer(0.8).timeout
				_check(not kit.is_flying() and G.cell_of(P) == a.other.at and not S.invulnerable, at + ": pousa do outro lado (%s)" % G.cell_of(P))
				if info.kind == "raft":
					var chest: Node2D = W.get_current_map().find_child(info.id, true, false)
					_check(P.global_position.distance_to(chest.global_position) <= 70.0, at + ": baú ao alcance")
					await _walk_to(chest)
					await _shot(info.id + ".png")
					_check(not chest.open().is_empty(), at + ": baú abre")
					var step: Vector2i = G.cell_of(P)
					_check(not G.is_walkable(step), at + ": criaturas não sobem na jangada")
				a.other.interact(P)
				await create_timer(0.8).timeout
				_check(G.cell_of(P) == a.at, at + ": volta")
			"shortcut":
				var a := _spot(info.id)
				await _put(a.at)
				await _shot(info.id + ".png")
				a.interact(P)
				await _wait(3)
				_check(G.cell_of(P) == a.other.at, at + ": passa pela fenda")
				a.other.interact(P)
				await _wait(3)
				_check(G.cell_of(P) == a.at, at + ": e volta")
			"niche":
				var a := _spot(info.id)
				await _put(a.at)
				a.interact(P)
				await _wait(2)
				_check(a.is_empty() and a.open_niche(P).is_empty(), at + ": abre uma vez")
			"lava":
				await _lava(info, at)

func _walk_to(chest: Node2D) -> void:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var c: Vector2i = G.world_to_cell(chest.global_position) + d
		if G.can_enter(c, P):
			await _put(c)
			return

## Da margem ao baú andando por cima da lava: cabe no tempo das botas?
func _lava(info: Dictionary, at: String) -> void:
	var goal := Vector2i(int(info.at[0]), int(info.at[1]))
	var seen := {goal: 0}
	var line: Array[Vector2i] = [goal]
	var shore := goal
	while not line.is_empty() and shore == goal:
		var c: Vector2i = line.pop_front()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if seen.has(n) or not G.can_enter(n, P):
				continue
			seen[n] = int(seen[c]) + 1
			line.append(n)
			if G.is_walkable(n):
				shore = n
				break
	_check(shore != goal, at + ": há margem")
	_check(int(seen.get(shore, 99)) * 0.23 * 2.0 < 5.0, at + ": ida e volta em %.1f s" % (int(seen.get(shore, 99)) * 0.46))
	var chest: Node2D = W.get_current_map().find_child(info.id, true, false)
	_check(chest.global_position.distance_to(G.cell_to_world(shore)) > 52.0 or int(seen[shore]) <= 1, at + ": da margem não se abre")
	await _walk_to(chest)
	_check(G.is_lava(G.cell_of(P)), at + ": em pé na lava")
	await create_timer(0.3).timeout
	_check(kit.heat() > 0.0, at + ": as botas esquentam")
	await _shot(info.id + ".png")
	_check(not chest.open().is_empty(), at + ": cofre abre")
	if info.id == "tool_lava_ow_1":
		var hp: int = S.hp
		await create_timer(3.0).timeout
		_check(S.hp >= hp, at + ": cinco segundos sem queimar")
		await create_timer(3.4).timeout
		_check(S.hp < hp, at + ": depois queima (%d → %d)" % [hp, S.hp])
	await _put(shore)

func _foe(id: String, cell: Vector2i, calm := false) -> Node2D:
	var e: Node2D = load("res://scenes/enemies/enemy.tscn").instantiate()
	e.enemy_id = id
	e.level = 40
	e.position = G.cell_to_world(cell)
	W.get_current_map().add_child(e)
	e.neutral = calm
	return e

func _fight() -> void:
	W.load_map_now("overworld")
	await _wait(5)
	paused = false
	await _clear()
	var c := Vector2i(31, 52)
	await _put(c)
	S.invulnerable = true
	var tool: GDScript = load("res://scripts/abilities/tool_hook.gd")
	var spell: Dictionary = _g("SpellDB").get_spell("tool_hook")
	var wolf := _foe("skeleton", c + Vector2i(6, 0))
	await _wait(3)
	tool.cast(P, spell, S, Vector2.RIGHT, wolf.global_position)
	await _wait(1)
	_check(is_instance_valid(wolf) and G.cell_distance(G.cell_of(wolf), G.cell_of(P)) == 1, "gancho puxa a criatura para o lado")
	_check(wolf.is_stunned() or wolf.is_slowed(), "e a atordoa")
	await _shot("puxao.png")
	await _clear()
	await _put(c)
	var boss := _foe("troll", c + Vector2i(6, 0))
	boss.rank = "elite"
	await _wait(2)
	var there: Vector2i = G.cell_of(boss)
	tool.cast(P, spell, S, Vector2.RIGHT, boss.global_position)
	await _wait(1)
	_check(G.cell_distance(G.cell_of(P), there) <= 2 and G.cell_of(P).x > c.x + 2, "criatura pesada: quem voa é o jogador (%s)" % G.cell_of(P))
	await _clear()
	await _put(c)
	S.stamina = 50.0
	tool.cast(P, spell, S, Vector2.RIGHT, P.global_position)
	_check(S.stamina > 50.0, "sem alvo devolve o vigor")
	# Lanterna
	var dead := _foe("skeleton", c + Vector2i(2, 0))
	var beast := _foe("wolf", c + Vector2i(-2, 0))
	await _wait(2)
	load("res://scripts/abilities/tool_lantern.gd").cast(P, {}, S, Vector2.RIGHT, P.global_position)
	_check(dead.is_scared() and not beast.is_scared(), "clarão assusta só o morto-vivo")
	await create_timer(0.15).timeout
	await _shot("clarao.png")
	await create_timer(1.6).timeout
	_check(G.cell_distance(G.cell_of(dead), G.cell_of(P)) >= 4, "e ele foge (%d células)" % G.cell_distance(G.cell_of(dead), G.cell_of(P)))
	await create_timer(3.4).timeout
	_check(not dead.is_scared(), "o medo passa")
	await _clear()
	# Botas
	await _put(c)
	var chaser := _foe("wolf", c + Vector2i(-1, 0))
	await _wait(2)
	P.start_dash(3, 10.0, true, Vector2i.RIGHT)
	await create_timer(0.5).timeout
	_check(get_nodes_in_group("ash_trail").size() >= 2, "a esquiva deixa fogo (%d)" % get_nodes_in_group("ash_trail").size())
	await _shot("rastro.png")
	var burned := false
	for i in 30:
		await create_timer(0.1).timeout
		burned = burned or is_instance_valid(chaser) and load("res://scripts/combat/states.gd").has(chaser, "burning")
	_check(burned, "quem persegue pega fogo")
	await create_timer(1.0).timeout
	_check(get_nodes_in_group("ash_trail").is_empty(), "o rastro apaga")
	S.invulnerable = false
	await _clear()
