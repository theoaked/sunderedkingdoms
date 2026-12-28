extends "res://tools/check_quest_content.gd"
## O vaivém do trono vazio: quantas vezes a história manda o jogador de uma
## cidade a outra, as caronas de graça, as cartas que Lawrence traz e o ataque
## ao moinho com os inimigos andando de verdade.
## Godot --headless --path . --script res://tools/check_trono_caminho.gd -- --save-path=<pasta temporária>/ [--shots=<pasta>]

const LAWRENCE := "altarrubra_ceifeiro"
const TOWNS := {"trigal": Vector2i(210, -107), "altarrubra": Vector2i(330, -7), "moinho": Vector2i(495, -40)}
var shot_dir := ""

func _file() -> String:
	return "trono"

func _check_data(_ids: Array) -> void:
	pass

func _in_order(_ids: Array) -> Array:
	return ["contratos"]

func _play(_id: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shot_dir = a.trim_prefix("--shots=")
	Engine.time_scale = 1.0
	_trips()
	await _rides()
	await _letters()
	await _miller()
	await _mill()

func _shot(title: String) -> void:
	if shot_dir.is_empty():
		return
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [shot_dir, title])

## Missões até `last` feitas; `now` em curso na etapa `step`.
func _stage(last: int, now := 0, step := 0, status := 1) -> void:
	await _close()
	for i in range(1, 9):
		log_._state.erase("trono_%d" % i)
		if i <= last:
			_mark_done("trono_%d" % i)
	if now > 0:
		log_._state["trono_%d" % now] = {"status": status, "progress": 0, "step": step, "done": []}
	log_.step_changed.emit("trono_1")
	root.get_node("Story").touch(true)
	await _wait_frames()
	await _close()

func _town(cell: Vector2i) -> String:
	var best := ""
	for t: String in TOWNS:
		if best.is_empty() or Vector2(cell - TOWNS[t]).length() < Vector2(cell - TOWNS[best]).length():
			best = t
	return best

func _home(npc_id: String) -> String:
	for c: Dictionary in load("res://scripts/world/story_world.gd").cast().values():
		if c.get("npc") == npc_id and c.has("cell"):
			return _town(Vector2i(int(c.cell[0]), int(c.cell[1])))
	var n := _npc(npc_id)
	return _town(grid.cell_of(n)) if n else "altarrubra"  # Bertram, na cadeira da corte

func _trips() -> void:
	var route: Array = []
	for i in range(1, 9):
		var id := "trono_%d" % i
		var q: Dictionary = db.get_quest(id)
		var stops: Array = [_home(q.giver_npc_id)]
		for s: Dictionary in q.steps:
			if s.has("target"):
				stops.append(_home(s.target))
			else:
				var c: Array = s.cell if s.has("cell") else s.points[0].cell
				stops.append(_town(Vector2i(int(c[0]), int(c[1]))))
		stops.append(_home(log_.ender(id)))
		for t: String in stops:
			if route.is_empty() or route[-1] != t:
				route.append(t)
	print("caminho: ", " > ".join(route))
	_expect(route.count("trigal") == 4 and route.size() - 1 == 9, "travessias: %d" % (route.size() - 1))

func _ride(npc_id: String, label: String, to: Vector2i) -> void:
	_expect(await _talk(npc_id), "falar com %s" % npc_id)
	var gold: int = player.get_node("Inventory").gold
	var hour: float = clock.minutes
	if not _expect(await _press(label), "%s: carona (%s)" % [npc_id, _labels()]):
		return
	_expect(await _wait_until(func() -> bool: return Vector2(grid.cell_of(player) - to).length() <= 3.0), "%s: chegou em %s" % [npc_id, grid.cell_of(player)])
	await _wait_until(func() -> bool: return not paused)
	_expect(not paused, "%s: o jogo segue depois da viagem" % npc_id)
	_expect(player.get_node("Inventory").gold == gold and clock.minutes > hour, "%s: de graça, e o tempo passa" % npc_id)

func _offers(npc_id: String, label: String) -> bool:
	await _talk(npc_id)
	return _labels().any(func(l: String) -> bool: return l.contains(label))

func _rides() -> void:
	await _stage(1)
	_expect(not await _offers("trigal_camponesa", "Uma carona"), "sem carona antes da revelação (Rose)")
	_expect(not await _offers(LAWRENCE, "carroça da Rose"), "sem carona antes da revelação (Lawrence)")
	await _stage(2)
	await _ride("trigal_camponesa", "Uma carona", Vector2i(323, -36))
	await _ride(LAWRENCE, "carroça da Rose", Vector2i(212, -112))
	await _stage(3, 4, 4)
	_expect(not await _offers("moinho_moleira", "carroça da farinha"), "a Dawn só leva depois do ataque")
	await _stage(3, 4, 4, 2)
	await _ride("moinho_moleira", "carroça da farinha", Vector2i(323, -36))
	await _stage(7)
	_expect(not await _offers("altarrubra_juiz", "carroça do tribunal"), "o juiz só leva na última viagem")
	await _stage(7, 8)
	await _ride("altarrubra_juiz", "carroça do tribunal", Vector2i(212, -112))
	root.get_node("Story").legacy_crown = true
	await _stage(8)
	_expect(not await _offers("trigal_camponesa", "Uma carona"), "coroada a rainha, a Rose volta à roça")
	root.get_node("Story").legacy_crown = false
	await _stage(0)

## Entrega e pedido seguinte na mesma conversa, sem ir a Trigal.
func _letters() -> void:
	for n: int in [3, 4, 6]:
		await _stage(n - 1, n, db.get_quest("trono_%d" % n).steps.size() - 1, 2)
		await _talk(LAWRENCE)
		_expect(await _press("Concluir: "), "carta %d: entrega (%s)" % [n, _labels()])
		await _shot("carta_%d" % n)
		await _press("Receber")
		var next: String = db.get_quest("trono_%d" % (n + 1)).name
		_expect(await _press("Missão: " + next), "carta %d: pedido seguinte (%s)" % [n, _labels()])
		await _shot("pedido_%d" % (n + 1))
		_expect(await _press("Aceito."), "carta %d: aceite" % n)
		if n == 4:
			_expect(await _press("Melhor assim."), "o embrulho vem na mesma conversa (%s)" % str(_labels()))
			_expect(log_.step_index("trono_5") == 1, "embrulho entregue")
	# A notícia sobre Agnes continua sendo dada em pessoa.
	await _stage(4, 5, 6, 2)
	_expect(await _offers("lia", "Concluir: "), "Leah ouve sobre Agnes em Trigal")
	await _press("Concluir: ")
	await _press("Receber")
	_expect(_labels().any(func(l: String) -> bool: return l.contains("Despesas com cera")), "e pede a sexta missão ali mesmo")

func _miller() -> void:
	await _stage(5, 6, 4)
	_expect(_npc("dalva_cidade") == null, "a Dawn ainda não chegou à cidade")
	await _stage(5, 6, 5)
	var dawn := _npc("dalva_cidade")
	if _expect(dawn != null, "a Dawn está em Altarrubra"):
		_expect(grid.cell_distance(grid.cell_of(dawn), grid.cell_of(_npc("altarrubra_juiz"))) <= 4, "ao lado do juiz")
		await _goto(grid.cell_of(dawn) + Vector2i(1, 1))
		await _shot("dawn_cidade")
	await _stage(6, 7, 1)
	_expect(_npc("dalva_cidade") == null and _npc("audiencia_dalva") != null, "na audiência há uma só Dawn")

## Os capangas chegam ao jogador; ninguém fica preso no moinho.
func _mill() -> void:
	load("res://scripts/globals/debug_mode.gd").godmode = false
	await _stage(3, 4, 4)
	var step: Dictionary = log_.objective("trono_4")
	_expect(step.type == "defend", "ataque ao moinho")
	var c := Vector2i(int(step.cell[0]), int(step.cell[1]))
	await _goto(c + Vector2i(0, 1))
	await _wait_until(func() -> bool: return _built("trono_4", step))
	await _shot("moinho_antes")
	var live: Dictionary = _quest_world().state_of("trono_4")
	_expect(player.global_position.distance_to(live.nodes[0].global_position) <= live.nodes[0].interact_range, "sacos ao alcance")
	live.nodes[0].interact(player)
	for w: Array in step.waves:
		_expect(await _wait_until(func() -> bool: return live.mobs.size() == int(w[0].count)), "onda de %d" % int(w[0].count))
		_expect(live.mobs.all(func(m: Node) -> bool: return String(m.get_meta("title", "")) == "Capanga do conde"), "nome dos capangas")
		var near := func() -> bool:
			player.stats.hp = player.stats.max_hp
			return live.mobs.all(func(m: Variant) -> bool: return is_instance_valid(m) and grid.cell_distance(grid.cell_of(m), grid.cell_of(player)) <= 2)
		_expect(await _wait_until(near, 12.0), "todos chegam ao jogador: %s" % str(live.mobs.map(func(m: Node) -> Vector2i: return grid.cell_of(m))))
		await _shot("moinho_onda_%d" % int(w[0].count))
		_slay(live.mobs)
		await create_timer(1.0).timeout
	_expect(await _wait_until(func() -> bool: return log_.get_status("trono_4") == 2), "moinho salvo")
