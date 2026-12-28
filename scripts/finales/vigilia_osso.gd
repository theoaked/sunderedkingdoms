extends FinaleFight
## A Vigília de Osso (A Hora sob Valgelo): o relógio da enfermaria anda em
## ponteiros. Antes de cada badalada ele marca no chão a trilha que vai
## repetir, da primeira pegada à última; quem atravessa pelo lado das últimas
## encontra as primeiras já vencidas. As mantas ficam ao sul, os berços ao
## norte. Com os três cobertos, a parteira segura o pêndulo e o escudo cai. O
## elo de gelo o faz recomeçar: quebrado, o relógio não se fecha mais.

const CRADLES: Array[Vector2i] = [Vector2i(-6, -4), Vector2i(0, -4), Vector2i(6, -4)]
const CHESTS: Array[Vector2i] = [Vector2i(-6, 5), Vector2i(0, 5), Vector2i(6, 5)]
const LINK := Vector2i(0, -2)
const STEP := Color(0.62, 0.86, 1.0)
const CHIME := Color(1.0, 0.8, 0.35)
const HOLD_OPEN := 9.0
const GAP := 0.26

var held := 0
var _cradles: Array[QuestPoint] = []
var _chests: Array[QuestPoint] = []
var _link: QuestPoint
var _next := 3.5
var _toll := 0.0
var _side := 1
var _lost := 1
var _trail: Array[Vector2i] = []
var _trail_left := 0.0
var _art := Node2D.new()

func phases() -> Array: return [0.66, 0.33]

func on_start() -> void:
	_art.z_index = 3
	_art.draw.connect(_draw_art)
	add_child(_art)
	for at in CRADLES:
		_cradles.append(add_point(center + at, "berco", Lang.t("Cobrir"), Lang.t("Berço vazio"), _cover))
	for at in CHESTS:
		_chests.append(add_point(center + at, "mantas", Lang.t("Pegar a manta"), Lang.t("Baú das mantas"), _take))
	shield(true)
	say(Lang.t("O relógio se levanta. As pegadas mostram onde ele vai pisar."))

func on_phase(n: int) -> void:
	_lost = n + 1
	say(Lang.t("O juramento recomeça. %d mantas caem dos berços.") % _lost)
	if alive() < 3:
		summon("frost_skeleton", n, {"cell": center + Vector2i(0, 2), "level": boss.level - 6, "name": Lang.t("Ponteiro partido")})
	shield(true)

func covered() -> int:
	return _cradles.filter(func(p: QuestPoint) -> bool: return p._spent).size()

func _take(_p: QuestPoint) -> void:
	held += 1

func _cover(p: QuestPoint) -> void:
	if held == 0:
		p.rearm()
		say(Lang.t("Falta a manta. Os baús ficam na parede de baixo."))
		return
	held -= 1
	if covered() == CRADLES.size():
		say(Lang.t("A parteira segura o pêndulo. Quebre o elo de gelo!"))
		stun(2.5)
		expose(HOLD_OPEN)

func on_exposed() -> void:
	if is_instance_valid(_link):
		return
	_link = add_point(center + LINK, "elo_gelo", Lang.t("Quebrar"), Lang.t("Elo de gelo"), _break, 1.2)

func _break(_p: QuestPoint) -> void:
	# Sem prazo: só um novo juramento (a próxima fase) fecha o relógio.
	_exposed = 0.0
	say(Lang.t("O elo se parte. O pêndulo não acha onde recomeçar."))

func on_shielded() -> void:
	if is_instance_valid(_link):
		points.erase(_link)
		_link.queue_free()
		_link = null
	var down := _cradles.filter(func(p: QuestPoint) -> bool: return p._spent)
	down.shuffle()
	for p: QuestPoint in down.slice(0, _lost):
		p.rearm()
	_lost = 1
	# Sempre há manta para cada berço descoberto.
	var spare := _chests.filter(func(p: QuestPoint) -> bool: return not p._spent).size() + held
	for p in _chests:
		if spare < CRADLES.size() - covered() and p._spent:
			p.rearm()
			spare += 1

func on_tick(delta: float) -> void:
	_trail_left = maxf(0.0, _trail_left - delta)
	_next -= delta
	if _next <= 0.0 and _stunned <= 0.0:
		_walk()
	if phase > 0:
		_toll -= delta
		if _toll <= 0.0 and _trail_left <= 0.0:
			_toll = 6.5 - phase
			warn(ring(boss_cell(), 1.0, 3.6), 1.1, 1.0, {"color": CHIME})
	_art.queue_redraw()

## A trilha atravessa a sala entre os baús e os berços.
func _walk() -> void:
	_side = -_side
	var delay: float = [1.4, 1.2, 1.0][phase]
	var y := center.y
	_trail.clear()
	for i in 9:
		_trail.append(Vector2i(center.x + _side * (-8 + i * 2), y))
		y = clampi(y + randi_range(-1, 1), center.y - 1, center.y + 2)
	for i in _trail.size():
		var at := _trail[i]
		warn(disc(at, 1.5), delay + i * GAP, 1.1, {"color": STEP, "landed": func(_hit: bool) -> void: move_boss(at)})
	_trail_left = delay + _trail.size() * GAP
	_next = _trail_left + 5.2 - phase
	stun(_trail_left)

func on_end() -> void:
	held = 0
	_trail.clear()
	_art.queue_redraw()
	say(Lang.t("O pêndulo para. Na janela, a luz passa do peitoril."))

## Setas entre as pegadas (o sentido da trilha), mantas na mão e o tempo que
## o relógio ainda fica aberto.
func _draw_art() -> void:
	if _trail_left > 0.0:
		for i in _trail.size() - 1:
			var a := Grid.cell_to_world(_trail[i])
			var b := Grid.cell_to_world(_trail[i + 1])
			var d := (b - a).normalized()
			var mid := (a + b) * 0.5
			var side := Vector2(-d.y, d.x)
			_art.draw_colored_polygon(PackedVector2Array([mid + d * 9, mid - d * 5 + side * 7, mid - d * 1, mid - d * 5 - side * 7]), Color(0.08, 0.12, 0.26, 0.9))
			_art.draw_colored_polygon(PackedVector2Array([mid + d * 7, mid - d * 3 + side * 5, mid, mid - d * 3 - side * 5]), Color(0.93, 0.98, 1.0))
	if held > 0:
		var head := player().position + Vector2(-(held * 11) / 2.0, -50)
		for i in held:
			var r := Rect2(head + Vector2(i * 11, 0), Vector2(10, 7))
			_art.draw_rect(r, Color(0.13, 0.1, 0.2))
			_art.draw_rect(r.grow(-1), Color(0.25, 0.45, 0.75))
			_art.draw_line(r.position + Vector2(1, 3.5), r.position + Vector2(9, 3.5), Color.WHITE, 1.0)
	if _exposed > 0.0 and is_instance_valid(boss):
		var at := boss.position + Vector2(0, -78)
		_art.draw_circle(at, 9.0, Color(0.13, 0.1, 0.2))
		_art.draw_arc(at, 6.0, -PI / 2, -PI / 2 + TAU * _exposed / HOLD_OPEN, 20, CHIME, 4.0)

func auto_play(who: Node2D) -> void:
	if not is_shielded():
		if is_instance_valid(_link) and _link.can_interact():
			_go(who, _link)
		return
	for p in _chests:
		if held + covered() < CRADLES.size() and p.can_interact():
			return _go(who, p)
	for p in _cradles:
		if held > 0 and p.can_interact():
			return _go(who, p)

func _go(who: Node2D, p: QuestPoint) -> void:
	var at := Grid.world_to_cell(p.position)
	if Grid.cell_of(who) != at:
		who._mover.teleport(Grid.cell_to_world(Grid.nearest_free(at, who)))
	p.interact(who)
