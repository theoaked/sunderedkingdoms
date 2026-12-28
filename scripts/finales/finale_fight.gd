class_name FinaleFight
extends Node2D
## Base das lutas dos finais. Cada chefe tem um script que estende este e
## reage aos ganchos `on_*`; a etapa `boss` da missão indica o script em
## `fight`. O QuestWorld cria a luta quando o jogador entra na sala, desfaz se
## ele morre ou sai e fecha a etapa quando o chefe cai.
##
## Regras do contrato (docs/historico/roadmaps/lore.md): todo golpe forte avisa antes no
## chão (`warn`), nada depende só de som, dá para vencer sozinho com qualquer
## classe, e `auto_play` resolve a mecânica nos testes.

signal won

const WARN := Color(1.0, 0.32, 0.2)

var boss: Node2D
var step: Dictionary = {}
var memory := false
var center := Vector2i.ZERO
## Sala da luta em células. Sair dela (com folga) recomeça a luta.
var arena := Rect2i()
var phase := 0
var minions: Array = []
var points: Array[QuestPoint] = []
var time := 0.0

var _warns: Array = []
var _exposed := 0.0
var _shielded := false
var _stunned := 0.0
var _over := false
var _marks := Node2D.new()

# ------------------------------------------------------------------ ganchos

## Frações de vida em que `on_phase(n)` é chamado (n = 1, 2…).
func phases() -> Array: return []
func on_start() -> void: pass
func on_phase(_n: int) -> void: pass
func on_tick(_delta: float) -> void: pass
func on_exposed() -> void: pass
func on_shielded() -> void: pass
func on_end() -> void: pass

## Só para testes: um passo de quem entende a luta (usar o objeto certo…). O
## teste chama a cada 0,1 s e bate no chefe sempre que ele está sem escudo.
func auto_play(_player: Node2D) -> void: pass

# ------------------------------------------------------------------ ciclo

func setup(at: Vector2i, info: Dictionary, room: Rect2i, enemy: Node2D) -> void:
	center = at
	step = info
	arena = room
	boss = enemy

func _ready() -> void:
	add_to_group("finale_fight")
	# O piso das masmorras é pintado em -1 e cobriria os avisos; no mundo
	# aberto, com células negativas, 0 ficaria por cima das pessoas.
	_marks.z_index = 0 if arena.position.y >= 0 else -1
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	boss.stats.died.connect(_finish)
	boss.stats.hp_changed.connect(_on_hp)
	on_start()

func _finish() -> void:
	if _over:
		return
	_over = true
	on_end()
	_clear()
	won.emit()

func _clear() -> void:
	_warns.clear()
	for m: Variant in minions:
		if is_instance_valid(m) and not m._dying:
			Grid.release_all(m)
			m.queue_free()
	minions.clear()
	for p in points:
		if is_instance_valid(p):
			p.queue_free()
	points.clear()
	_marks.queue_redraw()

## Desfaz a luta sem vitória.
func cancel() -> void:
	_over = true
	_clear()
	if is_instance_valid(boss) and not boss._dying:
		Grid.release_all(boss)
		boss.queue_free()
	queue_free()

func _on_hp(now: int, total: int) -> void:
	var marks := phases()
	while not _over and now > 0 and phase < marks.size() and float(now) / float(total) <= float(marks[phase]):
		phase += 1
		on_phase(phase)

func _physics_process(delta: float) -> void:
	if _over or not is_instance_valid(boss) or boss._dying:
		return
	time += delta
	if _stunned > 0.0:
		_stunned -= delta
		if _stunned <= 0.0:
			boss.set_physics_process(true)
	if _exposed > 0.0:
		_exposed -= delta
		if _exposed <= 0.0:
			shield(true)
	for w: Dictionary in _warns.duplicate():
		w.left -= delta
		if w.left <= 0.0:
			_warns.erase(w)
			_land(w)
	on_tick(delta)
	_marks.queue_redraw()

# ------------------------------------------------------------------ ferramentas

func player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D

func player_cell() -> Vector2i:
	return Grid.cell_of(player())

func boss_cell() -> Vector2i:
	return Grid.cell_of(boss)

func say(text: String) -> void:
	EventBus.toast_requested.emit(text)

func is_shielded() -> bool:
	return _shielded

## Com escudo o chefe não perde vida; a luta mostra o anel em volta dele.
func shield(on: bool) -> void:
	var before := _shielded
	_shielded = on
	_exposed = 0.0
	boss.stats.invulnerable = on
	if on and not before:
		on_shielded()
	elif before and not on:
		on_exposed()

## Tira o escudo por `seconds`; ele volta sozinho.
func expose(seconds: float) -> void:
	shield(false)
	_exposed = seconds

## O chefe para no lugar por `seconds`.
func stun(seconds: float) -> void:
	_stunned = maxf(_stunned, seconds)
	boss.set_physics_process(false)

func move_boss(cell: Vector2i) -> void:
	boss.grid_teleport(Grid.cell_to_world(Grid.nearest_free(cell, boss)))

## Aviso no chão que vira golpe. `power` multiplica o dano do chefe (0 = só
## marca). opts: color, landed: Callable(hit: bool), who: Callable() -> bool
## (filtro extra de quem é atingido).
func warn(cells: Array, delay: float, power := 1.0, opts := {}) -> void:
	var inside := cells.filter(func(c: Vector2i) -> bool: return Grid.is_walkable(c))
	_warns.append({"cells": inside, "left": delay, "delay": delay, "power": power, "opts": opts})

func warnings() -> Array:
	return _warns

func _land(w: Dictionary) -> void:
	var hit: bool = player_cell() in w.cells and (not w.opts.has("who") or w.opts.who.call())
	if hit and w.power > 0.0:
		strike(w.power)
	if w.opts.has("landed"):
		w.opts.landed.call(hit)

## Dano direto no jogador, na escala do golpe comum do chefe.
func strike(power := 1.0) -> void:
	player().stats.take_damage(maxi(1, roundi(boss.attack_damage * power)), boss)

func summon(mob: String, count := 1, opts := {}) -> Array:
	var out: Array = []
	for i in count:
		var at: Vector2i = opts.get("cell", center + Vector2i(randi_range(-4, 4), randi_range(-3, 3)))
		var info := {"mob": mob, "level": int(opts.get("level", boss.level))}
		for key in ["name", "power"]:
			if opts.has(key):
				info[key] = opts[key]
		var e: Node2D = _world()._spawn(at, info)
		e.aggro_range = maxf(e.aggro_range, 640.0)
		e.set_meta("no_loot", true)
		e.xp_reward = 0
		minions.append(e)
		out.append(e)
	return out

func alive() -> int:
	return minions.filter(func(m: Variant) -> bool: return is_instance_valid(m) and not m._dying).size()

func _world() -> QuestWorld:
	return get_parent() as QuestWorld

## Objeto que o jogador usa na luta. `on_used(point)` roda a cada uso; chame
## `point.rearm()` para liberar de novo.
func add_point(cell: Vector2i, kind: String, verb: String, label: String, on_used: Callable, hold := 0.0) -> QuestPoint:
	var p := QuestPoint.new()
	p.setup("", points.size(), {"kind": kind, "verb": verb, "label": label, "hold": hold})
	p.position = Grid.cell_to_world(cell)
	p.used.connect(func(_i: int) -> void:
		p.spend()
		on_used.call(p))
	add_child(p)
	points.append(p)
	return p

# ------------------------------------------------------------------ formas

static func disc(at: Vector2i, radius: float) -> Array:
	var out: Array = []
	var r := ceili(radius)
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if Vector2(x, y).length() <= radius:
				out.append(at + Vector2i(x, y))
	return out

static func ring(at: Vector2i, inner: float, outer: float) -> Array:
	return disc(at, outer).filter(func(c: Vector2i) -> bool: return Vector2(c - at).length() > inner)

static func line(from: Vector2i, to: Vector2i, width := 0) -> Array:
	var out := {}
	var n := maxi(maxi(absi(to.x - from.x), absi(to.y - from.y)), 1)
	for i in n + 1:
		var c := Vector2i(Vector2(from).lerp(Vector2(to), float(i) / n).round())
		for y in range(-width, width + 1):
			for x in range(-width, width + 1):
				out[c + Vector2i(x, y)] = true
	return out.keys()

func row(y: int) -> Array:
	return range(arena.position.x, arena.end.x).map(func(x: int) -> Vector2i: return Vector2i(x, y))

func column(x: int) -> Array:
	return range(arena.position.y, arena.end.y).map(func(y: int) -> Vector2i: return Vector2i(x, y))

# ------------------------------------------------------------------ desenho

func _draw_marks() -> void:
	for w: Dictionary in _warns:
		var color: Color = w.opts.get("color", WARN)
		var ready: float = 1.0 - w.left / maxf(w.delay, 0.01)
		for c: Vector2i in w.cells:
			var r := Rect2(Vector2(c * Grid.TILE), Vector2(Grid.TILE, Grid.TILE)).grow(-1.0)
			_marks.draw_rect(r, Color(color, 0.16 + 0.12 * ready))
			_marks.draw_rect(Rect2(r.get_center() - r.size * ready * 0.5, r.size * ready), Color(color, 0.3))
			_marks.draw_rect(r, Color(color, 0.85), false, 1.0)
	if _shielded and is_instance_valid(boss):
		var at := boss.position + Vector2(0, 4)
		var turn := time * 1.5
		for i in 6:
			_marks.draw_arc(at, 24.0, turn + TAU * i / 6.0, turn + TAU * (i + 0.7) / 6.0, 6, Color(0.6, 0.85, 1.0, 0.9), 2.0)
