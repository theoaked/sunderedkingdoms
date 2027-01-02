class_name QuestWorld
extends Node2D
## A parte das missões que acontece no mapa: pontos de uso, lugares a
## visitar, defesas em ondas, escoltas e caças de nome próprio. Um por mapa
## (filho do GameMap). Refaz tudo a partir do QuestLog, então trocar de mapa
## ou carregar o save só recomeça a luta ou a escolta em curso.

const TICK := 0.25
## A criatura única surge quando o jogador chega perto e some se ele foge.
const HUNT_NEAR := 24
const HUNT_FAR := 60
## Quem se afasta mais que isto além do raio abandona a defesa.
const FLEE := 16
const EnemyScene := preload("res://scenes/enemies/enemy.tscn")
const QuestChase := preload("res://scripts/world/quest_chase.gd")

var map_id := ""
## quest_id -> {step, nodes, mobs, wave, fight, escort, ambushed}
var _live: Dictionary = {}
## Marcas que ficam no mundo depois da missão (`keep`).
var _kept: Dictionary = {}
var _scenery: Dictionary = {}
var _dirty := true

func _ready() -> void:
	add_to_group("quest_world")
	y_sort_enabled = true
	map_id = String(get_parent().get("map_id"))
	QuestLog.step_changed.connect(_on_step_changed)
	QuestLog.restored.connect(_restart)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.player_died.connect(_on_player_died)
	var timer := Timer.new()
	timer.timeout.connect(_tick)
	add_child(timer)
	timer.start(TICK)

func _on_step_changed(_id: String) -> void:
	_dirty = true

func _restart() -> void:
	for id: String in _live.keys():
		_drop(id)
	for id: String in _kept:
		for n: Node in _kept[id]:
			n.queue_free()
	_kept.clear()
	_dirty = true

func here(step: Dictionary) -> bool:
	return String(step.get("map", "overworld")) == map_id

## Nós de cada missão em curso, para testes e para o marcador do mapa.
func state_of(quest_id: String) -> Dictionary:
	return _live.get(quest_id, {})

func _tick() -> void:
	if _dirty:
		_sync()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var cell := Grid.cell_of(player)
	_tick_memory(cell)
	for id: String in _live.keys():
		if not _live.has(id):
			continue
		var live: Dictionary = _live[id]
		match String(live.step.type):
			"visit": _tick_visit(id, live, cell)
			"defend": _tick_defend(id, live, cell)
			"bounty": _tick_bounty(id, live, cell)
			"escort": _tick_escort(id, live)
			"chase": _tick_chase(id, live, cell)
			"boss": _tick_boss(id, live, cell)

func _sync() -> void:
	_dirty = false
	var wanted := {}
	for id in QuestLog.get_active_ids():
		var step := QuestLog.objective(id)
		if QuestLog.is_live(id) and here(step) and step.get("type") in ["visit", "use", "defend", "bounty", "escort", "chase", "boss", "decide"]:
			wanted[id] = step
	for id: String in _live.keys():
		if not wanted.has(id) or not is_same(wanted[id], _live[id].step):
			_drop(id)
	for id: String in wanted:
		if not _live.has(id):
			_live[id] = {"step": wanted[id], "nodes": [], "mobs": [], "wave": 0, "fight": false, "escort": null, "ambushed": 0}
			_build(id, _live[id])
		for n: Node in _live[id].nodes:
			n.refresh()
	_sync_kept()
	_sync_scenery()
	_sync_memories()
	Grid.refresh_props(get_parent())

func _build(id: String, live: Dictionary) -> void:
	var step: Dictionary = live.step
	match String(step.type):
		"use":
			for i: int in step.points.size():
				var info: Dictionary = step.points[i]
				live.nodes.append(_point(id, i, cell_of(info), {
					"kind": info.get("kind", step.get("kind", "clue")), "label": info.get("label", ""), "mount": info.get("mount", ""),
					"pickup": info.get("pickup", step.get("pickup", false)),
					"verb": info.get("verb", step.get("verb", Lang.t("Examinar"))), "lines": info.get("lines", []), "hold": step.get("hold", 0.0)}))
		"defend":
			live.nodes.append(_point(id, -1, cell_of(step), {"kind": step.get("kind", "banner"),
				"label": step.get("label", ""), "verb": step.get("verb", Lang.t("Começar a defesa"))}))
		"decide":
			var own: Array = step.options.filter(func(o: Dictionary) -> bool: return o.has("cell"))
			if own.is_empty():
				live.nodes.append(_point(id, -1, cell_of(step), {"kind": step.get("kind", "altar"),
					"label": step.get("label", ""), "verb": step.get("verb", Lang.t("Decidir"))}))
			for o: Dictionary in own:
				live.nodes.append(_point(id, step.options.find(o), cell_of(o), {"kind": o.get("kind", step.get("kind", "altar")),
					"label": o.label, "verb": o.get("verb", step.get("verb", Lang.t("Decidir")))}))
		"escort":
			live.nodes.append(_point(id, -1, cell_of(step), {"npc": step.npc, "label": step.name, "verb": Lang.t("Acompanhar")}))

static func cell_of(info: Dictionary, key := "cell") -> Vector2i:
	return Vector2i(int(info[key][0]), int(info[key][1]))

func _point(id: String, index: int, cell: Vector2i, info: Dictionary) -> QuestPoint:
	var p := QuestPoint.new()
	p.setup(id, index, info)
	p.position = Grid.cell_to_world(cell)
	p.used.connect(_on_point_used.bind(id))
	add_child(p)
	return p

func _on_point_used(index: int, id: String) -> void:
	var live: Dictionary = _live.get(id, {})
	if live.is_empty():
		return
	match String(live.step.type):
		"use":
			var info: Dictionary = live.step.points[index]
			var why := QuestLog.use_point(id, index)
			if not why.is_empty():
				EventBus.toast_requested.emit(why)
			else:
				# A última coleta também anima, mesmo que _sync remova toda a etapa.
				var point: QuestPoint = live.nodes[index]
				if point.info.pickup:
					point.play_pickup()
				elif not String(point.info.mount).is_empty():
					point.release_mount()
				if info.has("ambush"):
					_ambush(live, info.ambush, cell_of(info))
				if info.has("lines"):
					EventBus.note_requested.emit(String(info.get("label", QuestDB.get_quest(id).name)), info.lines)
			_sync()
		"defend":
			if not QuestLog.period_ok(live.step):
				EventBus.toast_requested.emit(Lang.t("Só %s.") % QuestLog.PERIOD_WHEN[live.step.period])
			elif not live.fight:
				live.fight = true
				live.wave = 0
				live.nodes[0].hide_prompt(true)
				_next_wave(id, live)
		"decide":
			EventBus.decision_requested.emit(id, index)
		"escort":
			_start_escort(id, live)

## `scenery` da missão: peças que ficam no mundo até ela ser entregue.
func _sync_scenery() -> void:
	for id in QuestDB.all_ids():
		var pieces: Array = QuestDB.get_quest(id).get("scenery", [])
		if pieces.is_empty():
			continue
		var wanted: bool = QuestLog.get_status(id) != QuestLog.Status.COMPLETED and here(pieces[0])
		if wanted and not _scenery.has(id):
			_scenery[id] = pieces.map(func(info: Dictionary) -> QuestPoint:
				var p := _point(id, -1, cell_of(info), {"kind": info.kind, "label": "", "verb": ""})
				p.settle()
				return p)
		elif not wanted and _scenery.has(id):
			for n: Node in _scenery[id]:
				n.queue_free()
			_scenery.erase(id)

func _sync_kept() -> void:
	for id in QuestDB.all_ids():
		if QuestLog.get_status(id) == QuestLog.Status.NOT_STARTED or _kept.has(id):
			continue
		var steps := QuestDB.steps(id)
		var passed := steps.size() if QuestLog.get_status(id) >= QuestLog.Status.COMPLETABLE else QuestLog.step_index(id)
		for i in passed:
			var step: Dictionary = steps[i]
			if not step.get("keep", false) or not here(step):
				continue
			if not QuestLog.step_applies(id, step):
				continue
			for info: Dictionary in step.points:
				var p := _point(id, -1, cell_of(info), {"kind": info.get("kind", step.get("kind", "clue")), "label": "", "verb": "", "pickup": false})
				p.settle()
				_kept.get_or_add(id, []).append(p)

func _drop(id: String) -> void:
	var live: Dictionary = _live[id]
	_live.erase(id)
	for n: Node in live.nodes:
		n.queue_free()
	_clear_mobs(live)
	if is_instance_valid(live.escort):
		live.escort.dismiss()
	if is_instance_valid(live.get("runner")):
		live.runner.queue_free()
	if is_instance_valid(live.get("battle")):
		live.battle.cancel()

func _clear_mobs(live: Dictionary) -> void:
	for m: Variant in live.mobs:
		if is_instance_valid(m) and not m._dying:
			Grid.release_all(m)
			m.queue_free()
	live.mobs.clear()

# ------------------------------------------------------------------ inimigos

## Cria um inimigo já em alerta. `info`: mob, name, power (vida), level.
func _spawn(cell: Vector2i, info: Dictionary) -> Node2D:
	var e := EnemyScene.instantiate()
	e.enemy_id = String(info.mob)
	e.level = int(info.get("level", 0))
	e.position = Grid.cell_to_world(Grid.nearest_free(cell))
	if info.has("name"):
		e.set_meta("title", String(info.name))
	get_parent().add_child(e)
	e.neutral = false
	if info.has("power"):
		var power := float(info.power)
		e.stats.max_hp = roundi(e.stats.max_hp * power)
		e.stats.hp = e.stats.max_hp
		e.stats.refresh()
		e.attack_damage = roundi(e.attack_damage * sqrt(power))
		e.xp_reward = roundi(e.xp_reward * power)
		var visual := e.get_node_or_null("Visual") as Node2D
		if visual:
			visual.modulate = Color(1.0, 0.86, 0.72)
	return e

## Células livres em volta de `center`, a pé dele, entre `near` e `far`.
func _ring(center: Vector2i, count: int, near := 5, far := 8) -> Array[Vector2i]:
	var seen := {center: 0}
	var queue: Array[Vector2i] = [center]
	var found: Array[Vector2i] = []
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if seen[c] >= near and Grid.can_enter(c):
			found.append(c)
		if seen[c] >= far:
			continue
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not seen.has(c + d) and Grid.is_walkable(c + d):
				seen[c + d] = seen[c] + 1
				queue.append(c + d)
	found.shuffle()
	return found.slice(0, count) if not found.is_empty() else [center]

func _group(live: Dictionary, center: Vector2i, info: Dictionary) -> void:
	var count := int(info.get("count", 1))
	var cells := _ring(center, count)
	for i in count:
		var e := _spawn(cells[i % cells.size()], info)
		# Quem vem para a luta não espera o jogador chegar perto.
		e.aggro_range = maxf(e.aggro_range, 640.0)
		live.mobs.append(e)

func _ambush(live: Dictionary, info: Dictionary, center: Vector2i) -> void:
	EventBus.toast_requested.emit(String(info.get("cry", Lang.t("Emboscada!"))))
	_group(live, center, info)

static func _alive(live: Dictionary) -> int:
	return live.mobs.filter(func(m: Variant) -> bool: return is_instance_valid(m) and not m._dying).size()

func _on_enemy_killed(enemy: Node, _xp: int) -> void:
	for id: String in _live.keys():
		var live: Dictionary = _live[id]
		if live.step.type == "bounty" and live.get("prey") == enemy:
			QuestLog.finish_step(id)

func _on_player_died() -> void:
	for id: String in _live:
		var live: Dictionary = _live[id]
		if live.fight:
			_reset_fight(id, live, Lang.t("A defesa caiu. Volte ao lugar para recomeçar."))
		elif live.step.type == "bounty":
			_clear_mobs(live)
			live.erase("prey")
		elif is_instance_valid(live.get("battle")):
			live.battle.cancel()
			live.battle = null
	if is_instance_valid(_memory):
		_memory.cancel()

# ------------------------------------------------------------------ etapas

func _tick_visit(id: String, live: Dictionary, cell: Vector2i) -> void:
	var step: Dictionary = live.step
	if Grid.cell_distance(cell, cell_of(step)) > int(step.get("radius", 4)):
		live.erase("warned")
		return
	if not QuestLog.period_ok(step):
		if not live.has("warned"):
			live["warned"] = true
			EventBus.toast_requested.emit(Lang.t("É aqui, mas só %s.") % QuestLog.PERIOD_WHEN[step.period])
		return
	QuestLog.finish_step(id)
	if step.has("lines"):
		EventBus.note_requested.emit(String(step.get("label", QuestDB.get_quest(id).name)), step.lines)

func _tick_defend(id: String, live: Dictionary, cell: Vector2i) -> void:
	if not live.fight:
		return
	if Grid.cell_distance(cell, cell_of(live.step)) > int(live.step.get("radius", 8)) + FLEE:
		_reset_fight(id, live, Lang.t("Você deixou o lugar. A defesa recomeça quando voltar."))
	elif _alive(live) == 0:
		live.mobs.clear()
		live.wave += 1
		QuestLog.set_progress(id, live.wave)
		if QuestLog.is_live(id) and _live.get(id) == live and is_same(QuestLog.objective(id), live.step):
			_next_wave(id, live)

func _next_wave(id: String, live: Dictionary) -> void:
	var waves: Array = live.step.waves
	if live.wave >= waves.size():
		return
	EventBus.toast_requested.emit(Lang.t("Onda %d de %d") % [live.wave + 1, waves.size()])
	var wave: Variant = waves[live.wave]
	for info: Dictionary in (wave if wave is Array else [wave]):
		_group(live, cell_of(live.step), info)

func _reset_fight(id: String, live: Dictionary, why: String) -> void:
	live.fight = false
	live.wave = 0
	_clear_mobs(live)
	QuestLog.set_progress(id, 0)
	live.nodes[0].hide_prompt(false)
	EventBus.toast_requested.emit(why)

func _tick_bounty(id: String, live: Dictionary, cell: Vector2i) -> void:
	var step: Dictionary = live.step
	var lair := cell_of(step)
	var distance := Grid.cell_distance(cell, lair)
	var prey: Variant = live.get("prey")
	if prey != null and is_instance_valid(prey):
		if distance > HUNT_FAR:
			_clear_mobs(live)
			live.erase("prey")
		return
	if distance > HUNT_NEAR or not QuestLog.period_ok(step):
		return
	_clear_mobs(live)
	var info := {"mob": step.mob, "name": step.name, "power": step.get("power", 2.2), "level": step.get("level", 0)}
	live["prey"] = _spawn(lair, info)
	live.mobs.append(live.prey)
	if step.has("guards"):
		var cells := _ring(lair, int(step.guards.get("count", 2)), 2, 4)
		for c in cells:
			live.mobs.append(_spawn(c, step.guards))
	EventBus.toast_requested.emit(Lang.t("%s está por perto.") % QuestDB.steps(id)[QuestLog.step_index(id)].name)

func _start_escort(id: String, live: Dictionary) -> void:
	if is_instance_valid(live.escort):
		return
	var step: Dictionary = live.step
	var e := QuestEscort.new()
	e.set_meta("outfit_actor", "@" + id)
	e.setup_guest(step, get_tree().get_first_node_in_group("player"))
	e.position = Grid.cell_to_world(cell_of(step))
	e.lost.connect(_on_escort_lost.bind(id))
	live.escort = e
	live.ambushed = 0
	live.nodes[0].hide_prompt(true)
	live.nodes[0].hide()
	get_parent().add_child(e)
	EventBus.toast_requested.emit(String(step.get("start", Lang.t("%s está com você. Não vá longe.") % step.name)))
	QuestLog.markers_changed.emit()

func _on_escort_lost(why: String, id: String) -> void:
	var live: Dictionary = _live.get(id, {})
	if live.is_empty():
		return
	live.escort = null
	_clear_mobs(live)
	live.nodes[0].show()
	live.nodes[0].hide_prompt(false)
	EventBus.toast_requested.emit(why)
	QuestLog.markers_changed.emit()

func _tick_escort(id: String, live: Dictionary) -> void:
	if not is_instance_valid(live.escort):
		return
	var step: Dictionary = live.step
	var goal := cell_of(step, "to")
	var at: Vector2i = live.escort.get_cell()
	var whole := maxf(1.0, Vector2(cell_of(step)).distance_to(goal))
	var walked := 1.0 - Vector2(at).distance_to(goal) / whole
	var ambushes: Array = step.get("ambush", [])
	if live.ambushed < ambushes.size() and walked >= float(ambushes[live.ambushed].at):
		_ambush(live, ambushes[live.ambushed], at)
		live.ambushed += 1
	if Grid.cell_distance(at, goal) <= int(step.get("radius", 4)):
		live.escort.arrive()
		live.escort = null
		live.mobs.clear()
		QuestLog.finish_step(id)

## O fugitivo aparece quando o jogador está por perto e solta emboscadas no
## caminho, como a escolta.
func _tick_chase(id: String, live: Dictionary, cell: Vector2i) -> void:
	var step: Dictionary = live.step
	if not is_instance_valid(live.get("runner")):
		if Grid.cell_distance(cell, cell_of(step)) > HUNT_NEAR or float(live.get("rest", 0.0)) > 0.0:
			live["rest"] = maxf(0.0, float(live.get("rest", 0.0)) - TICK)
			return
		var route := Grid.find_path(cell_of(step), cell_of(step, "to"), null, true)
		if route.is_empty():
			push_warning("%s: perseguição sem caminho" % id)
			return
		var runner := QuestChase.new()
		runner.set_meta("outfit_actor", "@" + id)
		runner.setup(step, route)
		runner.position = Grid.cell_to_world(cell_of(step))
		runner.caught.connect(func() -> void:
			_clear_mobs(live)
			QuestLog.finish_step(id)
			if step.has("lines"):
				EventBus.note_requested.emit(String(step.name), step.lines))
		runner.escaped.connect(func() -> void:
			runner.queue_free()
			_clear_mobs(live)
			live["rest"] = 3.0
			EventBus.toast_requested.emit(Lang.t("%s escapou. Volte ao começo para tentar de novo.") % step.name))
		live["runner"] = runner
		live.ambushed = 0
		get_parent().add_child(runner)
		return
	var ambushes: Array = step.get("ambush", [])
	if live.ambushed < ambushes.size() and live.runner.progress() >= float(ambushes[live.ambushed].at):
		_ambush(live, ambushes[live.ambushed], live.runner.cell())
		live.ambushed += 1

## Para onde apontar: o destino, se a escolta já começou.
static func escort_running(tree: SceneTree, quest_id: String) -> bool:
	var world := tree.get_first_node_in_group("quest_world") as QuestWorld
	return world != null and is_instance_valid(world.state_of(quest_id).get("escort"))

# ------------------------------------------------------------------ finais

## Sala da luta: a do mapa do final, ou o raio da etapa.
func _arena(step: Dictionary) -> Rect2i:
	var room: Array = FinaleMap.def(map_id).get("boss_room", [])
	if not room.is_empty():
		return Rect2i(int(room[0]), int(room[1]), int(room[2]), int(room[3]))
	var r := int(step.get("radius", 7))
	return Rect2i(cell_of(step) - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1))

func start_fight(step: Dictionary, memory := false) -> FinaleFight:
	var enemy := _spawn(cell_of(step), {"mob": step.mob, "name": step.name, "level": step.get("level", 0)})
	enemy.aggro_range = maxf(enemy.aggro_range, 900.0)
	if memory:
		enemy.set_meta("no_loot", true)
		enemy.xp_reward = 0
	var fight: FinaleFight = load(step.fight).new() if step.has("fight") else FinaleFight.new()
	fight.memory = memory
	fight.setup(cell_of(step), step, _arena(step), enemy)
	add_child(fight)
	return fight

func _tick_boss(id: String, live: Dictionary, cell: Vector2i) -> void:
	var room := _arena(live.step)
	if is_instance_valid(live.get("battle")):
		if not room.grow(3).has_point(cell):
			live.battle.cancel()
			live.battle = null
			EventBus.toast_requested.emit(Lang.t("Você deixou a sala. A luta recomeça quando voltar."))
		return
	if not room.has_point(cell):
		return
	live["battle"] = start_fight(live.step)
	live.battle.won.connect(func() -> void:
		live.battle.queue_free()
		live.battle = null
		WorldManager.register_boss_kill(live.step.mob)
		QuestLog.finish_step(id))

## Lutas já vencidas podem ser revividas na mesma sala, sem prêmio.
var _memory: FinaleFight
var _memory_points: Dictionary = {}

func _sync_memories() -> void:
	for id: String in QuestDB.all_ids():
		if _memory_points.has(id) or QuestLog.get_status(id) != QuestLog.Status.COMPLETED:
			continue
		for step: Dictionary in QuestDB.steps(id):
			if step.get("type") == "boss" and here(step) and step.get("memory", true):
				var p := QuestPoint.new()
				p.setup("", -1, {"kind": "altar", "label": String(step.name), "verb": Lang.t("Relembrar a luta")})
				p.position = Grid.cell_to_world(cell_of(step))
				p.used.connect(func(_i: int) -> void: _relive(step))
				add_child(p)
				_memory_points[id] = p
				break

func _relive(step: Dictionary) -> void:
	if is_instance_valid(_memory):
		return
	_memory = start_fight(step, true)
	for p: QuestPoint in _memory_points.values():
		p.hide()
	Grid.refresh_props(get_parent())
	_memory.won.connect(_memory.queue_free)
	_memory.tree_exited.connect(func() -> void:
		if not is_inside_tree():
			return
		for p: QuestPoint in _memory_points.values():
			p.show()
		Grid.refresh_props(get_parent()))

func _tick_memory(cell: Vector2i) -> void:
	if is_instance_valid(_memory) and not _memory.arena.grow(3).has_point(cell):
		_memory.cancel()
