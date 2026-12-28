extends FinaleFight
## O Batedor de Amanhã (A Garganta do Eco): a figura mira onde o jogador vai
## estar se repetir o último passo. A investida segue até a parede; se passar
## por um suporte de gelo, a corneta cai e o teto desaba, menos nos nichos que
## Leif marcou com carvão. Sem as três cornetas ela perde a antecipação e a
## lasca fica à mostra.

const PILLARS: Array[Vector2i] = [Vector2i(-6, 0), Vector2i(6, 0), Vector2i(0, 4)]
const NICHES: Array[Vector2i] = [Vector2i(-7, 6), Vector2i(7, 6), Vector2i(0, -2)]
const DASH := Color(0.55, 0.8, 1.0)
const ROOF := Color(1.0, 0.55, 0.3)
const OPEN_TIME := 11.0
## Quanto do último movimento ele espera ver de novo (células).
const REACH := 3.0

var _pillars: Array[QuestPoint] = []
var _wait := 2.4
var _roof_left := 0.0
var _roof_wait := 0.0
var _fallen := 1
var _echo: Array[Vector2i] = []
var _steps: Array = []
var _shadow := Vector2i.ZERO
var _aiming := 0.0
var _streak: Array[Vector2] = []
var _streak_left := 0.0
var _art := Node2D.new()

func phases() -> Array: return [0.55, 0.2]

func on_start() -> void:
	_art.z_index = 3
	_art.draw.connect(_draw_art)
	add_child(_art)
	for at in NICHES:
		add_point(center + at, "carvao", "", Lang.t("Nicho de Leif"), func(_p: QuestPoint) -> void: pass).hide_prompt(true)
	for at in PILLARS:
		var p := add_point(center + at, "suporte_gelo", "", Lang.t("Corneta no gelo"), func(_p: QuestPoint) -> void: pass)
		p.hide_prompt(true)
		_pillars.append(p)
	shield(true)
	say(Lang.t("Ela mira no seu próximo passo. Recue para um suporte de gelo e saia de lado."))

func on_phase(n: int) -> void:
	if n == 1:
		_fallen = 2
		say(Lang.t("Duas cornetas voltam a crescer. Agora a investida ecoa."))
		shield(true)
	else:
		say(Lang.t("A lasca treme. Ela só sabe repetir."))
		shield(false)

func standing() -> Array:
	return _pillars.filter(func(p: QuestPoint) -> bool: return not p._spent)

## As cornetas que o eco refaz quando ele se fecha de novo.
func on_shielded() -> void:
	for p in _pillars:
		if _fallen > 0 and p._spent:
			p.rearm()
			_fallen -= 1
	_fallen = 1

func on_tick(delta: float) -> void:
	_watch(delta)
	_aiming = maxf(0.0, _aiming - delta)
	_streak_left = maxf(0.0, _streak_left - delta)
	if _roof_left > 0.0:
		_roof_left -= delta
		if _roof_left <= 0.0 and is_shielded() and standing().is_empty():
			say(Lang.t("Sem as cornetas, ela não sabe para onde você vai."))
			expose(OPEN_TIME)
	elif phase >= 2:
		_roof_wait -= delta
		if _roof_wait <= 0.0:
			_roof()
	_wait -= delta
	if _wait <= 0.0 and _roof_left <= 0.0 and _aiming <= 0.0:
		_aim()
	_art.queue_redraw()

## Guarda por onde o jogador andou nos últimos instantes.
func _watch(delta: float) -> void:
	for s: Dictionary in _steps:
		s.age += delta
	_steps = _steps.filter(func(s: Dictionary) -> bool: return s.age < 0.8)
	_steps.append({"cell": player_cell(), "age": 0.0})

## Onde ele acha que o jogador vai estar: o último movimento, repetido.
func foreseen() -> Vector2i:
	var here := player_cell()
	var moved := Vector2(here - _steps[0].cell).limit_length(REACH) if not _steps.is_empty() else Vector2.ZERO
	for part: float in [1.0, 0.66, 0.33]:
		var c := here + Vector2i((moved * part).round())
		if arena.has_point(c) and Grid.is_walkable(c):
			return c
	return here

func _aim() -> void:
	var from := boss_cell()
	_shadow = foreseen()
	var dir := Vector2(_shadow - from)
	if dir.length() < 1.0:
		dir = Vector2(Vector2i.RIGHT if from.x < center.x else Vector2i.LEFT)
	dir = dir.normalized()
	var to := from
	for i in range(1, 24):
		var c := from + Vector2i((dir * i).round())
		if not arena.has_point(c) or not Grid.is_walkable(c):
			break
		to = c
	_echo = [from, to]
	var delay: float = [1.15, 1.05, 0.95][phase]
	_aiming = delay + 0.2
	stun(delay + 0.3)
	warn(line(from, to, 1), delay, 1.3, {"color": DASH, "landed": _land_dash})
	if phase >= 1:
		# O eco: a mesma linha, outra vez.
		_aiming += 0.8
		warn(line(from, to, 1), delay + 0.8, 0.9, {"color": DASH})
	_wait = _aiming + [2.2, 1.9, 1.5][phase]

func _land_dash(_hit: bool) -> void:
	var a := Vector2(_echo[0])
	var b := Vector2(_echo[1])
	var struck: QuestPoint = null
	var best := INF
	for p: QuestPoint in standing():
		var at := Vector2(Grid.world_to_cell(p.position))
		var near := Geometry2D.get_closest_point_to_segment(at, a, b)
		if near.distance_to(at) <= 1.5 and near.distance_to(a) < best:
			best = near.distance_to(a)
			struck = p
	_streak = [Grid.cell_to_world(_echo[0]), Grid.cell_to_world(_echo[1])]
	_streak_left = 0.35
	if struck == null:
		move_boss(_echo[1])
		return
	var at := Grid.world_to_cell(struck.position)
	_streak[1] = Grid.cell_to_world(at)
	move_boss(at)
	struck.spend()
	var left := standing().size()
	say(Lang.t("Uma corneta cai. Restam %d. O teto vem junto: corra para o X!") % left if left else Lang.t("A última corneta cai. O teto vem junto: corra para o X!"))
	_roof()

func shelter() -> Array:
	var out: Array = []
	for at in NICHES:
		out.append_array(disc(center + at, 1.0))
	return out

func _roof() -> void:
	var safe := shelter()
	var cells: Array = []
	for y in range(arena.position.y, arena.end.y):
		for x in range(arena.position.x, arena.end.x):
			if not Vector2i(x, y) in safe:
				cells.append(Vector2i(x, y))
	_roof_left = 2.6
	_roof_wait = 10.0
	stun(2.6)
	warn(cells, 2.5, 1.6, {"color": ROOF})

func on_end() -> void:
	_art.queue_redraw()
	say(Lang.t("A armadura cai vazia. Na neve, uma lasca ainda treme."))

func _draw_art() -> void:
	if _aiming > 0.0:
		# A sombra do próximo salto.
		var at := Grid.cell_to_world(_shadow)
		_art.draw_set_transform(at + Vector2(0, 8), 0.0, Vector2(1.0, 0.45))
		_art.draw_circle(Vector2.ZERO, 13.0, Color(0.05, 0.08, 0.2, 0.75))
		_art.draw_arc(Vector2.ZERO, 15.0, 0, TAU, 24, Color(0.75, 0.92, 1.0), 2.0)
		_art.draw_set_transform(Vector2.ZERO)
		_art.draw_rect(Rect2(at + Vector2(-5, -14), Vector2(10, 20)), Color(0.05, 0.08, 0.2, 0.6))
		_art.draw_circle(at + Vector2(0, -19), 6.0, Color(0.05, 0.08, 0.2, 0.6))
	if _roof_left > 0.0:
		for c in NICHES:
			var at := Grid.cell_to_world(center + c)
			_art.draw_arc(at, 40.0 + sin(time * 8.0) * 3.0, 0, TAU, 32, Color(0.6, 1.0, 0.7), 3.0)
	if _streak_left > 0.0 and _streak.size() == 2:
		_art.draw_line(_streak[0], _streak[1], Color(0.75, 0.93, 1.0, _streak_left * 2.0), 18.0)
	if _exposed > 0.0 and is_instance_valid(boss):
		var at := boss.position + Vector2(0, -50)
		_art.draw_circle(at, 9.0, Color(0.13, 0.1, 0.2))
		_art.draw_arc(at, 6.0, -PI / 2, -PI / 2 + TAU * _exposed / OPEN_TIME, 20, Color(0.9, 0.5, 0.95), 4.0)

func auto_play(who: Node2D) -> void:
	var here := Grid.cell_of(who)
	if _roof_left > 0.0:
		if not here in shelter():
			_step_to(who, center + NICHES[0])
		return
	if _aiming > 0.0:
		var hot := {}
		for w: Dictionary in warnings():
			for c: Vector2i in w.cells:
				hot[c] = true
		if hot.has(here):
			for r in range(2, 7):
				for d: Vector2i in [Vector2i(0, r), Vector2i(0, -r), Vector2i(r, 0), Vector2i(-r, 0)]:
					if arena.has_point(here + d) and Grid.is_walkable(here + d) and not hot.has(here + d):
						return _step_to(who, here + d)
		return
	if not is_shielded() or standing().is_empty():
		return
	# Atrás de um suporte, na linha entre ele e a figura.
	var at := Grid.world_to_cell(standing()[0].position)
	var away := Vector2(at - boss_cell())
	var spot := at + Vector2i((away.normalized() * 1.0).round()) if away.length() >= 1.0 else at + Vector2i.LEFT
	if Grid.cell_distance(here, spot) > 1:
		_step_to(who, spot)

func _step_to(who: Node2D, cell: Vector2i) -> void:
	who._mover.teleport(Grid.cell_to_world(Grid.nearest_free(cell, who)))
