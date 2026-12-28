extends FinaleFight
## Cervo de Sete Invernos (A Estrada de Dentro, cap. 33). Com a galhada ele não
## se fere. Baixa a cabeça, risca a pista e investe em linha reta: se houver um
## marco de pé no caminho, a pedra parte e ele fica aberto. A cada marco partido
## a mata envelhece a sala inteira, menos em volta da carroça, que recua uma
## curva. No terceiro, a galhada cai e não há mais escudo.

const MARCOS := [Vector2i(34, 46), Vector2i(48, 46), Vector2i(41, 53)]
## Onde a carroça das famílias para depois de cada marco.
const CURVES := [Vector2i(41, 45), Vector2i(34, 51), Vector2i(48, 51), Vector2i(41, 47)]
const REFUGE := 3.2
const AIM := 1.3
const SWEEP := 3.6
const BARK := Color(0.62, 0.42, 0.2)
const SAFE := Color(0.4, 0.95, 0.5)
const OPEN := 8.0

var _marcos: Array[QuestPoint] = []
var _broken := 0
var _wait := 2.0
var _refuge := false
var _streaks: Array = []
var _cart: QuestPoint

func phases() -> Array: return [0.7, 0.4]

func on_start() -> void:
	shield(true)
	for at: Vector2i in MARCOS:
		_marcos.append(_piece("b_marco", at))
	_cart = _piece("b_cart", CURVES[0])
	say(Lang.t("A galhada desvia tudo. Fique entre o cervo e um marco quando ele baixar a cabeça."))

## Peça de cenário da luta: aparece, não se usa.
func _piece(kind: String, at: Vector2i) -> QuestPoint:
	var p := add_point(at, kind, "", "", func(_p: QuestPoint) -> void: pass)
	p.settle(false)
	return p

## Ferido demais para a galhada que resta: ergue a cabeça de novo.
func on_phase(n: int) -> void:
	if _broken <= n and _broken < 3 and not is_shielded():
		shield(true)
		_wait = 1.0

func on_shielded() -> void:
	if time > 0.5:
		say(Lang.t("A galhada se fecha outra vez. Restam %d marcos de pé.") % (3 - _broken))

func on_tick(delta: float) -> void:
	for s: Dictionary in _streaks.duplicate():
		s.left -= delta
		if s.left <= 0.0:
			_streaks.erase(s)
	queue_redraw()
	if _refuge or _stunned > 0.0:
		return
	_wait -= delta
	if _wait <= 0.0:
		_aim()

# ------------------------------------------------------------------ investida

func _aim() -> void:
	_wait = 99.0
	stun(AIM + 0.1)
	var from := boss_cell()
	var dir := Vector2(player_cell() - from)
	dir = dir.normalized() if dir.length() > 0.1 else Vector2.DOWN
	var hit := -1
	var goal := from
	for i in range(1, 30):
		var c := Vector2i((Vector2(from) + dir * i).round())
		if not arena.has_point(c) or not Grid.is_walkable(c):
			break
		goal = c
		hit = _marco_near(c)
		if hit >= 0:
			break
	boss.get_node("Visual").face(dir)
	warn(line(from, goal, 1), AIM, 1.2, {"landed": _charge.bind(from, goal, hit)})

func _marco_near(c: Vector2i) -> int:
	for i in MARCOS.size():
		if not _marcos[i]._done and Grid.cell_distance(c, MARCOS[i]) <= 1:
			return i
	return -1

func _charge(_struck: bool, from: Vector2i, goal: Vector2i, hit: int) -> void:
	_streaks.append({"from": Grid.cell_to_world(from), "to": Grid.cell_to_world(goal), "left": 0.45})
	move_boss(goal)
	# A pista envelhece e fecha atrás dele.
	warn(line(from, goal, 0), 1.1, 0.6, {"color": BARK})
	if hit < 0:
		_wait = 2.4 if not is_shielded() else 1.8
		return
	_marcos[hit].settle(true)
	_broken += 1
	stun(2.6)
	if _broken >= 3:
		shield(false)
		boss.get_node("Visual")._set_base(LpcAppearance.mob_entry("cervo_sem_galhada"))
		say(Lang.t("O terceiro marco parte e a galhada cai inteira no chão."))
	else:
		expose(OPEN)
	_age()

## A mata envelhece a sala toda; só a curva da carroça fica de fora.
func _age() -> void:
	_refuge = true
	_cart.position = Grid.cell_to_world(CURVES[_broken])
	var safe := disc(CURVES[_broken], REFUGE)
	var all: Array = []
	for y in range(arena.position.y, arena.end.y):
		for x in range(arena.position.x, arena.end.x):
			if not Vector2i(x, y) in safe:
				all.append(Vector2i(x, y))
	say(Lang.t("O marco partiu! Recue até a carroça das famílias: a mata vai envelhecer o resto."))
	warn(safe, SWEEP, 0.0, {"color": SAFE})
	warn(all, SWEEP, 1.5, {"color": BARK, "landed": func(_hit: bool) -> void:
		_refuge = false
		_wait = 2.2})

func on_end() -> void:
	say(Lang.t("O cervo se deita. Em volta dele, a mata volta a ter uma idade só."))

func _draw() -> void:
	for s: Dictionary in _streaks:
		var a: float = s.left / 0.45
		var side: Vector2 = (s.to - s.from).normalized().orthogonal() * 9.0
		for k in [-1, 0, 1]:
			draw_line(s.from + side * k, s.to + side * k, Color(0.9, 0.86, 0.7, 0.5 * a), 3.0)

# ------------------------------------------------------------------ teste

## Atrai a investida: fica logo atrás de um marco de pé. Na mudança de idade,
## corre para a carroça.
func auto_play(p: Node2D) -> void:
	if _refuge:
		p._mover.teleport(Grid.cell_to_world(Grid.nearest_free(CURVES[_broken] + Vector2i(0, 1), p)))
		return
	if _broken >= 3 or not is_shielded() or not warnings().is_empty():
		return
	for i in MARCOS.size():
		if not _marcos[i]._done:
			var away := Vector2(MARCOS[i] - boss_cell()).normalized() * 1.6
			p._mover.teleport(Grid.cell_to_world(Grid.nearest_free(MARCOS[i] + Vector2i(away.round()), p)))
			return
