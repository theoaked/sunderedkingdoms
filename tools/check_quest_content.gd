extends "res://tools/check_save_menu.gd"
## Joga cada missão de data/quests/*.json do começo ao fim, pela conversa e
## pelos pontos de verdade, e confere os dados.
## Godot --headless --path . --script res://tools/check_quest_content.gd -- --save-path=<pasta temporária>/ [--only=<parte do id>] [--file=<arquivo sem .json>]

const MAPS_DIR := "res://data/quests"
var only := ""
var ok := 0
var log_: Node
var db: Node
var grid: Node
var clock: Node
var world: Node
var bus: Node
var player: Node2D
var panel: Node

func _expect(cond: bool, text: String) -> bool:
	if cond:
		ok += 1
	else:
		failures += 1
		print("FALHOU: ", text)
	return cond

## Arquivos de data/quests que este script joga (as variantes dividem o trabalho).
func _files() -> Array:
	return Array(DirAccess.get_files_at(MAPS_DIR)).filter(func(f: String) -> bool: return f.ends_with(".json"))

## Vazio: todos. As variantes check_quest_content_<arquivo>.gd escolhem um.
func _file() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--file="):
			return a.trim_prefix("--file=")
	return get_script().resource_path.get_file().get_basename().trim_prefix("check_quest_content").trim_prefix("_")

func _run() -> void:
	if not _prepare():
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	log_ = root.get_node("QuestLog")
	db = root.get_node("QuestDB")
	grid = root.get_node("Grid")
	clock = root.get_node("GameClock")
	world = root.get_node("WorldManager")
	bus = root.get_node("EventBus")
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames()
	player = current_scene.get_node("Player")
	panel = current_scene.get_node("DialoguePanel")
	load("res://scripts/world/enemy_spawner.gd").dormancy_enabled = true
	player.get_node("Stats").level = 100
	load("res://scripts/globals/debug_mode.gd").godmode = true
	var ids: Array = []
	var mine: Array = []
	for f: String in _files():
		for id: String in JSON.parse_string(FileAccess.get_file_as_string(MAPS_DIR + "/" + f)):
			ids.append(id)
			if _file().is_empty() or f == _file() + ".json":
				mine.append(id)
	_check_data(ids)
	Engine.time_scale = 6.0
	for id: String in _in_order(ids):
		if id == "contratos" or id in mine and (only.is_empty() or id.contains(only)):
			await _play(id)
		else:
			_mark_done(id)
	Engine.time_scale = 1.0
	print("%s: %d ok, %d falha(s)" % [String(get_script().resource_path).get_file().get_basename(), ok, failures])
	quit(1 if failures else 0)

func _mark_done(id: String) -> void:
	log_._state[id] = {"status": 3, "progress": 0, "step": 0}

func _in_order(ids: Array) -> Array:
	var out: Array = []
	var left := ids.duplicate()
	while not left.is_empty():
		var before := left.size()
		for id: String in left.duplicate():
			if _reqs(id).all(func(r: String) -> bool: return not r in left):
				out.append(id)
				left.erase(id)
		if not _expect(left.size() < before, "requisitos em círculo: %s" % str(left)):
			break
	return out

func _reqs(id: String) -> Array:
	var r: Variant = db.get_quest(id).get("requires", [])
	return r if r is Array else [r]

# ------------------------------------------------------------------ dados

func _check_data(ids: Array) -> void:
	var items := root.get_node("ItemDB")
	var mobs := root.get_node("MobDB")
	var npcs := {}
	for n in get_nodes_in_group("npc"):
		npcs[String(n.npc_id)] = n
	# Elenco da história (data/cast), que entra e sai conforme a missão.
	for c: Dictionary in load("res://scripts/world/story_world.gd").cast().values():
		if c.has("npc"):
			npcs[c.npc] = c
		if c.has("over"):
			npcs[c.over] = c  # quem está na cena e hoje faz outro papel
	var story := root.get_node("Story")
	for id: String in ids:
		var q: Dictionary = db.get_quest(id)
		for key in ["name", "description", "giver_npc_id", "return_to", "offer", "done", "steps", "reward"]:
			_expect(q.has(key), "%s sem %s" % [id, key])
		for key in ["offer", "done", "again"]:
			_expect(q.get(key, []) is Array, "%s: %s deve ser lista" % [id, key])
		_expect(npcs.has(q.giver_npc_id), "%s: quem pede não existe (%s)" % [id, q.giver_npc_id])
		_expect(String(q.name).length() <= 34, "%s: nome longo" % id)
		_expect(" ".join(q.offer).length() <= 420, "%s: oferta longa (%d)" % [id, " ".join(q.offer).length()])
		for r: String in _reqs(id):
			_expect(db.has_quest(r), "%s: requisito %s" % [id, r])
		for r: String in story.quests_in(q.get("when", "")):
			_expect(db.has_quest(r), "%s: condição cita %s" % [id, r])
		var rewards: Array = q.reward.get("items", []).duplicate()
		var options: Array = []
		for s: Dictionary in q.steps:
			for o: Dictionary in s.get("options", []):
				options.append(o.id)
		for o: String in q.reward.get("by_choice", {}):
			_expect(o in options, "%s: recompensa da decisão %s" % [id, o])
			rewards.append_array(q.reward.by_choice[o].get("items", []))
		for e: Dictionary in rewards:
			_expect(items.has_item(e.item_id) and not items.is_legendary(e.item_id), "%s: item %s" % [id, e.item_id])
		for i in q.steps.size():
			var s: Dictionary = q.steps[i]
			var at := "%s etapa %d" % [id, i + 1]
			if s.has("if"):
				if s["if"] is String and not s["if"].contains(":"):
					_expect(s["if"] in options, at + ": decisão")
				for r: String in story.quests_in(s["if"]):
					_expect(db.has_quest(r), at + ": condição cita %s" % r)
			_expect(world.has_map(String(s.get("map", "overworld"))), at + ": mapa %s" % s.get("map"))
			if s.type == "boss":
				_expect(s.has("name") and s.has("cell"), at + ": chefe sem nome ou lugar")
				_expect(not s.has("fight") or ResourceLoader.exists(s.fight), at + ": luta %s" % s.get("fight"))
			if s.type == "decide":
				_expect(s.has("cell") or s.options.all(func(o: Dictionary) -> bool: return o.has("cell")), at + ": decisão sem lugar")
				_expect(" ".join(s.lines).length() <= 420, at + ": fala longa")
			_expect(s.type != "collect" or i == q.steps.size() - 1, at + ": coleta no meio")
			for key in ["lines", "missing"]:
				_expect(s.get(key, []) is Array, at + ": %s deve ser lista" % key)
			for point: Dictionary in s.get("points", []):
				_expect(point.get("lines", []) is Array, at + ": falas do ponto")
			for o: Dictionary in s.get("options", []):
				_expect(o.get("reply", []) is Array, at + ": resposta da decisão")
			if s.type in ["talk", "deliver", "choice"]:
				_expect(npcs.has(s.target), at + ": NPC %s" % s.target)
				_expect(" ".join(s.lines).length() <= 420, at + ": fala longa")
			if s.has("item"):
				_expect(items.has_item(s.item), at + ": item")
			if s.type == "collect":
				_expect(items.has_item(s.target), at + ": item")
			if s.type in ["kill", "bounty", "boss"]:
				_expect(not mobs.get_mob(s.get("mob", s.get("target"))).is_empty(), at + ": criatura")
			for w: Array in s.get("waves", []):
				for m: Dictionary in w:
					_expect(not mobs.get_mob(m.mob).is_empty(), at + ": criatura da onda")
			if s.type == "event":
				_expect(log_.EVENT_TEXT.has(s.event), at + ": acontecimento %s" % s.event)
				_expect(not s.has("target") or npcs.has(s.target), at + ": NPC do marcador")
				_expect(not s.has("mob") or not mobs.get_mob(s.mob).is_empty(), at + ": criatura do marcador")
			_expect(not log_.step_name(s).contains("{"), at + ": tecla desconhecida")
			for m: Dictionary in s.get("ambush", []):
				_expect(not mobs.get_mob(m.mob).is_empty(), at + ": emboscada")

func _reachable(cell: Vector2i, at: String) -> void:
	_expect(grid.is_walkable(cell), "%s: célula %s bloqueada" % [at, cell])

# ------------------------------------------------------------------ partida

func _npc(id: String) -> Node:
	for n in get_nodes_in_group("npc"):
		if String(n.npc_id) == id:
			return n
	return null

func _press(part: String) -> bool:
	for b: Button in panel.choices_box.get_children():
		if not b.disabled and b.text.contains(part):
			b.pressed.emit()
			await process_frame
			return true
	return false

func _labels() -> Array:
	return panel.choices_box.get_children().map(func(b: Button) -> String: return b.text)

func _talk(npc_id: String, map := "overworld") -> bool:
	await _close()
	if world.current_map_id != map:
		world.load_map_now(map)
		await _wait_frames(4)
	# O elenco acompanha a missão no quadro seguinte.
	await _wait_until(func() -> bool: return _npc(npc_id) != null, 2.0)
	var npc := _npc(npc_id)
	if npc == null:
		return false
	bus.dialogue_requested.emit(npc)
	await process_frame
	return true

## Fecha a conversa e as pistas que vierem atrás dela.
func _close() -> void:
	# Missões prévias dadas como feitas trazem várias pistas de uma vez.
	for i in 80:
		if panel.visible:
			panel._close()
		await process_frame
		await process_frame
		if not panel.visible and root.get_node("Story").pending_notes() == 0:
			return

func _goto(cell: Vector2i) -> void:
	player._mover.teleport(grid.cell_to_world(grid.nearest_free(cell, player)))
	await process_frame

func _wait_until(cond: Callable, seconds := 6.0) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await create_timer(0.05).timeout
		t += 0.05
	return cond.call()

func _slay(mobs: Array) -> void:
	for m: Variant in mobs:
		if is_instance_valid(m) and not m._dying:
			m.stats.take_damage(999999, player)

func _set_period(step: Dictionary) -> void:
	if step.has("period"):
		clock.set_hour({"manha": 9.0, "tarde": 14.0, "noite": 21.0}[step.period])

func _quest_world() -> Node:
	return current_scene.get_node("World/QuestWorld")

## O mundo troca de etapa no próximo tique; espera a etapa certa aparecer.
func _built(id: String, step: Dictionary) -> bool:
	return is_same(_quest_world().state_of(id).get("step"), step)

func _play(id: String) -> void:
	# O trono vazio se passa na regência; a lembrança de Dahlia, só em save antigo.
	if id.begins_with("trono_"):
		root.get_node("Story").legacy_crown = id == "trono_memoria"
		log_._state.erase("trono_8")  # outra missão pode tê-la dado como feita
		if id == "trono_memoria":
			for i in 8:
				log_._state.erase("trono_%d" % (i + 1))
		root.get_node("Story").touch(true)
		await _wait_frames(2)
	var q: Dictionary = db.get_quest(id)
	var stats := player.get_node("Stats")
	var inv := player.get_node("Inventory")
	for i in inv.slots.size():
		inv.slots[i] = {}
	for r: String in _reqs(id):
		if log_.get_status(r) != 3:
			_mark_done(r)
	log_._state.erase(id)
	_open_condition(q.get("when", ""), id)
	if q.has("requires_choice"):
		log_._state[q.requires_choice.quest]["choice"] = q.requires_choice.option
	stats.level = 100
	await _talk(q.giver_npc_id)
	if not _expect(await _press("Missão: " + q.name), "%s: oferta (%s)" % [id, _labels()]):
		return
	if not _expect(await _press("Aceito."), "%s: aceite" % id):
		return
	var guard := 0
	while log_.get_status(id) == 1 and guard < 20:
		guard += 1
		var step: Dictionary = log_.objective(id)
		var index: int = log_.step_index(id)
		var at := "%s etapa %d (%s)" % [id, index + 1, step.type]
		_expect(not log_.describe_progress(id).is_empty(), at + ": texto")
		_set_period(step)
		await _step(id, step, at)
		if not _expect(log_.get_status(id) != 1 or log_.step_index(id) != index, at + ": não avançou"):
			log_._state.erase(id)
			log_.step_changed.emit(id)
			await _close()
			return
	if not panel.visible or not _labels().any(func(l: String) -> bool: return l.contains("Receber")):
		await _talk(log_.ender(id))
		_expect(await _press("Concluir: " + q.name), "%s: entrega (%s)" % [id, _labels()])
	var gold: int = inv.gold
	var reward: Dictionary = db.reward(id, log_.choice_of(id))
	_expect(await _press("Receber"), "%s: recompensa" % id)
	_expect(log_.get_status(id) == 3, "%s: concluída" % id)
	_expect(inv.gold - gold == int(reward.gold), "%s: ouro %d de %d" % [id, inv.gold - gold, int(reward.gold)])
	for e: Dictionary in reward.get("items", []):
		_expect(inv.has_item(e.item_id, int(e.count)), "%s: recebeu %s" % [id, e.item_id])
	await _close()

func _step(id: String, step: Dictionary, at: String) -> void:
	var inv := player.get_node("Inventory")
	var map := String(step.get("map", "overworld"))
	var target: Script = load("res://scenes/ui/quest_target.gd")
	if step.type in ["visit", "use", "defend", "escort", "chase", "bounty", "boss", "decide"]:
		await _close()
		if world.current_map_id != map:
			if world.current_map_id != "overworld":
				world.load_map_now("overworld")
				await _wait_frames(4)
			if map != "overworld":
				_expect(not target.find_target(self, id, player.global_position).is_empty(), at + ": marcador da entrada")
				world.load_map_now(map)
				await _wait_frames(4)
	var mark: Dictionary = target.find_target(self, id, player.global_position)
	if step.type != "event" or step.has("target") or step.has("mob") or step.has("cell"):
		_expect(not mark.is_empty(), at + ": marcador no mapa")
	match String(step.type):
		"talk", "deliver", "choice":
			if step.type == "deliver":
				if step.has("gold"):
					inv.add_item("gold_coin", int(step.gold))
				else:
					inv.add_item(step.item, int(step.count))
			# A conversa pode já estar na página certa.
			var key := String(step.options[0].label) if step.type == "choice" else ("Entregar " if step.type == "deliver" else String(step.get("reply", "Entendido.")))
			if step.type == "choice" and q_has_reward_for(id, step):
				key = String(step.options[-1].label)
			if panel.visible and await _press(key):
				return
			await _talk(step.target, map)
			_expect(await _press(String(step.get("ask", db.get_quest(id).name))), at + ": assunto (%s)" % str(_labels()))
			_expect(await _press(key), at + ": resposta (%s)" % str(_labels()))
		"visit":
			var c := Vector2i(int(step.cell[0]), int(step.cell[1]))
			_reachable(c, at)
			await _goto(c)
			await _wait_until(func() -> bool: return log_.objective(id) != step or log_.get_status(id) != 1)
			await _close()
		"use":
			for i: int in step.points.size():
				# Com `count`, os pontos que sobram são os errados.
				if log_.get_status(id) != 1 or log_.objective(id) != step:
					break
				var c := Vector2i(int(step.points[i].cell[0]), int(step.points[i].cell[1]))
				_reachable(c, at)
				await _goto(c)
				var point: Node = null
				await _wait_until(func() -> bool: return _built(id, step))
				for n: Node in _quest_world().state_of(id).get("nodes", []):
					if n.index == i:
						point = n
				if not _expect(point != null and point.can_interact(), at + ": ponto %d" % (i + 1)):
					return
				if point.approach_cell != c:
					_reachable(point.approach_cell, at)
					await _goto(point.approach_cell)
				_expect(player.global_position.distance_to(point.global_position) <= point.interact_range, at + ": uso ao alcance")
				# Quem segura o botão luta antes: há criatura que puxa o jogador e interrompe.
				if float(step.get("hold", 0.0)) > 0.0:
					for foe: Node2D in get_nodes_in_group("enemy"):
						if foe.rank != "boss" and foe.global_position.distance_to(player.global_position) < 500.0:
							foe.queue_free()
				point.interact(player)
				_expect(await _wait_until(func() -> bool: return log_.objective(id) != step or log_.get_status(id) != 1 or i in log_.used_points(id), 12.0), at + ": uso %d" % (i + 1))
				await _close()
				_slay(_quest_world().state_of(id).get("mobs", []))
		"defend":
			var c := Vector2i(int(step.cell[0]), int(step.cell[1]))
			_reachable(c, at)
			await _goto(c)
			await _wait_until(func() -> bool: return _built(id, step))
			var live: Dictionary = _quest_world().state_of(id)
			live.nodes[0].interact(player)
			for w: Array in step.waves:
				var total := 0
				for m: Dictionary in w:
					total += int(m.count)
				_expect(await _wait_until(func() -> bool: return live.mobs.size() == total), at + ": onda com %d de %d" % [live.mobs.size(), total])
				for m: Node2D in live.mobs:
					var path: Array = grid.find_path(grid.cell_of(m), c, m, true)
					_expect(not path.is_empty() and path[-1] == c, at + ": inimigo sem caminho")
				_slay(live.mobs)
				await _wait_until(func() -> bool: return live.mobs.is_empty() or not live.mobs.any(func(m: Variant) -> bool: return is_instance_valid(m) and m._dying), 4.0)
		"bounty":
			var c := Vector2i(int(step.cell[0]), int(step.cell[1]))
			_reachable(c, at)
			await _goto(c + Vector2i(6, 0))
			await _wait_until(func() -> bool: return _quest_world().state_of(id).has("prey"))
			var live: Dictionary = _quest_world().state_of(id)
			if _expect(live.has("prey"), at + ": criatura surgiu"):
				_expect(String(live.prey.get_meta("title")) == step.name, at + ": nome")
				_slay([live.prey])
				await _wait_until(func() -> bool: return log_.objective(id) != step or log_.get_status(id) != 1)
		"chase":
			var c := Vector2i(int(step.cell[0]), int(step.cell[1]))
			var goal := Vector2i(int(step.to[0]), int(step.to[1]))
			_reachable(c, at)
			_reachable(goal, at)
			var path: Array = grid.find_path(c, goal, null, true)
			_expect(path.size() >= 30, at + ": corrida curta (%d)" % path.size())
			await _goto(c + Vector2i(9, 0))
			await _wait_until(func() -> bool: return is_instance_valid(_quest_world().state_of(id).get("runner")))
			var runner: Variant = _quest_world().state_of(id).get("runner")
			if _expect(is_instance_valid(runner) and not runner.running, at + ": espera parado"):
				await _goto(c + Vector2i(4, 0))
				_expect(await _wait_until(func() -> bool: return is_instance_valid(runner) and runner.running), at + ": foge")
				await create_timer(1.0).timeout
				_expect(is_instance_valid(runner) and runner.progress() > 0.0, at + ": corre")
				_slay(_quest_world().state_of(id).get("mobs", []))
				await _goto(runner.cell())
				await _wait_until(func() -> bool: return log_.objective(id) != step or log_.get_status(id) != 1)
				await _close()
		"decide":
			var o: Dictionary = step.options[-1] if q_has_reward_for(id, step) else step.options[0]
			if DECISIONS.has(id):
				o = step.options.filter(func(e: Dictionary) -> bool: return e.id == DECISIONS[id])[0]
			var place: Dictionary = o if o.has("cell") else step
			var c := Vector2i(int(place.cell[0]), int(place.cell[1]))
			_reachable(c, at)
			await _goto(c)
			await _wait_until(func() -> bool: return _built(id, step))
			for n: Node in _quest_world().state_of(id).nodes:
				if n.anchor_cell == c:
					if n.approach_cell != c:
						_reachable(n.approach_cell, at)
						await _goto(n.approach_cell)
					_expect(player.global_position.distance_to(n.global_position) <= n.interact_range, at + ": opção ao alcance")
					n.interact(player)
					break
			_expect(await _press(o.label), at + ": opção (%s)" % str(_labels()))
			await _close()
		"boss":
			await _boss(id, step, at)
		"escort":
			var c := Vector2i(int(step.cell[0]), int(step.cell[1]))
			var goal := Vector2i(int(step.to[0]), int(step.to[1]))
			_reachable(c, at)
			_reachable(goal, at)
			await _goto(c)
			await _wait_until(func() -> bool: return _built(id, step))
			var live: Dictionary = _quest_world().state_of(id)
			live.nodes[0].interact(player)
			await process_frame
			var guest: Node2D = live.escort
			for part: float in [0.35, 0.7, 1.0]:
				if not is_instance_valid(guest):
					break
				var stop := Vector2i(Vector2(c).lerp(goal, part)) if part < 1.0 else goal
				await _goto(stop)
				guest._mover.teleport(grid.cell_to_world(grid.nearest_free(stop, guest)))
				await create_timer(0.6).timeout
				_slay(live.mobs)
			await _wait_until(func() -> bool: return log_.objective(id) != step or log_.get_status(id) != 1)
		"event":
			await _close()
			log_._on_world_event(step.event, String(step.get("detail", "")))
		"kill":
			await _close()
			var enemy: Node = load("res://scripts/enemies/enemy.gd").new()
			enemy.enemy_id = step.target
			for i in int(step.count):
				bus.enemy_killed.emit(enemy, 0)
			enemy.free()
		"collect":
			await _close()
			inv.add_item(step.target, int(step.count))

## Decisão: joga a última opção quando só ela tem recompensa própria.
func q_has_reward_for(id: String, step: Dictionary) -> bool:
	return db.get_quest(id).reward.get("by_choice", {}).has(step.options[-1].id)

## Decisão a jogar em cada missão (as variantes do script mudam).
var DECISIONS := {}

## Deixa valer a condição `when` da missão: conclui as citadas e aplica a
## decisão ou o governo pedidos.
func _open_condition(cond: Variant, id: String) -> void:
	if cond is Array:
		for c: Variant in cond:
			_open_condition(c, id)
		return
	if cond is Dictionary:
		_open_condition(cond.any[0], id)
		return
	var p := String(cond).split(":")
	match p[0]:
		"done":
			if log_.get_status(p[1]) != 3:
				_mark_done(p[1])
		"choice":
			_mark_done(p[1])
			log_._state[p[1]]["choice"] = p[2]
		"past":
			log_._state[p[1]] = {"status": 1, "progress": 0, "step": int(p[2])}
		"crown":
			root.get_node("Story").legacy_crown = p[1] == "rainha"
			root.get_node("Story").touch(true)

## Joga a luta: usa a mecânica (`auto_play`) e bate só quando dá.
func _boss(id: String, step: Dictionary, at: String) -> void:
	var c := Vector2i(int(step.cell[0]), int(step.cell[1]))
	_reachable(c, at)
	await _goto(c + Vector2i(2, 2))
	await _wait_until(func() -> bool: return is_instance_valid(_quest_world().state_of(id).get("battle")))
	var fight: Node = _quest_world().state_of(id).get("battle")
	if not _expect(is_instance_valid(fight), at + ": a luta começou"):
		return
	_expect(String(fight.boss.get_meta("title", "")) == step.name, at + ": nome")
	var blows := 0
	var t := 0.0
	while t < 90.0 and is_instance_valid(fight) and is_instance_valid(fight.boss) and not fight.boss._dying:
		fight.auto_play(player)
		await create_timer(0.1).timeout
		t += 0.1
		if is_instance_valid(fight) and is_instance_valid(fight.boss) and not fight.boss.stats.invulnerable and not fight.boss._dying:
			# Sem o modo de teste: um vigésimo da vida por golpe, para passar por todas as fases.
			var st: Node = fight.boss.stats
			st.hp = maxi(0, st.hp - maxi(1, st.max_hp / 20))
			st.hp_changed.emit(st.hp, st.max_hp)
			blows += 1
			if st.hp == 0:
				st.is_dead = true
				st.died.emit()
	_expect(blows >= 20, at + ": chefe caiu depois de %d golpes em %d s" % [blows, t])
	await _wait_until(func() -> bool: return log_.objective(id) != step or log_.get_status(id) != 1)
	await _close()
