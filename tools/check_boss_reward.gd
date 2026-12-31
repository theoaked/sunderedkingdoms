extends "res://tools/check_build.gd"
## Baú de chefe: uma peça entre três (passo 4.4 do plano).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_boss_reward.gd -- --save-path=<tmp>/ [--shots=<pasta>]

const WHO := {"guerreiro": ["blades", "heavy"], "arqueiro": ["archery"], "mago": ["elemental"], "cavaleiro": ["defense", "blades"]}

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	await _new_game("mage")
	P = _player()
	G = _g("Grid")
	S = P.stats
	paused = false
	var R: GDScript = load("res://scripts/world/boss_reward.gd")
	var W := _g("WorldManager")
	var items := _g("ItemDB")
	var chests := []
	for id: String in W._chests:
		if R.is_boss_chest(id):
			chests.append(id)
	_check(chests.size() == 13, "treze baús de chefe (%d)" % chests.size())
	for who: String in WHO:
		var levels := {}
		for skill: String in S.get_skills():
			levels[skill] = 40 if skill in WHO[who] else 5
		S.set_skills(levels)
		var good := 0
		for id: String in chests:
			var three: Array = R.offer(id, S)
			var types := {}
			for p: String in three:
				types[items.get_item(p).type] = true
			_check(three.size() == 3 and types.size() == 3, "%s, %s: três tipos (%s)" % [who, id, three])
			var third: float = R.fit(three[2], S)
			good += int(R.fit(three[0], S) >= third and R.fit(three[1], S) >= third)
		_check(good == chests.size(), "%s: as duas primeiras combinam mais que a terceira (%d de %d)" % [who, good, chests.size()])
	W.load_map_now("dg_forte")
	await _wait(6)
	paused = false
	for e in get_nodes_in_group("enemy"):
		e.set_physics_process(false)
	var chest: Node2D = get_nodes_in_group("chest").filter(func(c: Node) -> bool: return c.chest_id == "dg_forte_reward")[0]
	var inv := P.get_node("Inventory")
	P.global_position = chest.global_position + Vector2(0, 32)
	var gold: int = inv.gold
	chest.interact(P)
	await create_timer(0.6).timeout
	var panel: Node = load("res://scenes/ui/choice_panel.gd").current(self)
	_check(panel != null and panel.options.size() == 3, "usar o baú abre a escolha")
	await _shot("bau.png")
	var want: Array = R.offer("dg_forte_reward", S)
	panel.close()
	_check(not chest.is_opened(), "fechar não gasta o baú")
	chest.interact(P)
	await _wait(3)
	load("res://scenes/ui/choice_panel.gd").current(self).choose(2)
	await _wait(2)
	_check(chest.is_opened() and inv.gold > gold, "leva o ouro")
	_check(inv.count_item(want[2]) == 1 and inv.count_item(want[0]) == 0 and inv.count_item(want[1]) == 0, "e só a peça escolhida")
	_check(chest.open().is_empty(), "aberto, não dá mais nada")
	gold = inv.gold
	W.register_boss_kill("barao_corvo")
	_check(not chest.is_opened(), "o chefe cai de novo e o baú se enche")
	_check(not want[2] in R.offer("dg_forte_reward", S), "a peça levada não volta")
	chest.take_piece(R.offer("dg_forte_reward", S)[0])
	_check(inv.gold == gold, "ouro só da primeira vez")
	# Mochila cheia: a peça fica no chão, com o item certo.
	for i in 400:
		if inv.add_item("iron_helmet", 1) > 0:
			break
	W.register_boss_kill("barao_corvo")
	var left_piece: String = R.offer("dg_forte_reward", S)[0]
	chest.take_piece(left_piece)
	await _wait(3)
	var ground := get_nodes_in_group("ground_pickup").filter(func(n: Node) -> bool: return n.item_id == left_piece)
	_check(ground.size() == 1, "com a mochila cheia, a peça cai no chão")
	_g("GameAudio").stop_all()
	_main.queue_free()
	await _wait(4)
	print("check_boss_reward: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)
