extends FinaleFight
## O Corretor de Mortos (Enfermaria à Deriva, cap. 43).
##
## Três rolos da cordoaria mantêm o Corretor protegido. A cada volta um deles
## estica um cabo: a linha range no chão e depois puxa quem estiver nela. O cabo
## fica tenso até a volta seguinte: cortá-lo no meio ou soltar a trava do rolo
## inutiliza aquele rolo e derruba a guarda dele por alguns segundos.
## Sem rolos, ele corre para o bote azul. Maren segura o leme, e o resto é
## duelo: sem escudo, com investidas avisadas em linha.

const ROLLS := [Vector2i(68, 13), Vector2i(74, 12), Vector2i(80, 13)]
const BOAT := Vector2i(81, 18)
const OPEN_TIME := 9.0
const ROPE := Color(0.95, 0.72, 0.35)
const PULL_EVERY := 6.5

var brakes: Array = []
var knife: QuestPoint
var duel := false
var _broken := {}
var _taut := -1
var _end := Vector2i.ZERO
var _next := 1.5
var _strain := 0.0
var _ropes := Node2D.new()

func phases() -> Array: return [0.7, 0.42, 0.15]

func on_start() -> void:
	_ropes.draw.connect(_draw_ropes)
	add_child(_ropes)
	for i in ROLLS.size():
		var p := add_point(ROLLS[i], "porto_reel", Lang.t("Soltar a trava"), Lang.t("Rolo da cordoaria"), _use.bind(i))
		p.hide_prompt(true)
		brakes.append(p)
	knife = add_point(center, "knots", Lang.t("Cortar o cabo"), Lang.t("Cabo tenso"), _use.bind(-1))
	_stow_knife()
	shield(true)
	say(Lang.t("Os cabos rangem. Quando um deles esticar, corte-o ou solte a trava do rolo."))

func _stow_knife() -> void:
	knife.hide()
	knife.rearm()

func on_tick(delta: float) -> void:
	_strain = maxf(0.0, _strain - delta)
	_ropes.queue_redraw()
	_next -= delta
	if _next > 0.0:
		return
	if duel:
		_lunge()
	elif is_shielded():
		_pull()

func _whole() -> Array:
	return range(ROLLS.size()).filter(func(i: int) -> bool: return not _broken.has(i))

## Escolhe o rolo, risca o cabo pelo jogador até a amurada e puxa.
func _pull() -> void:
	_slacken()
	var left := _whole()
	if left.is_empty():
		_start_duel()
		return
	_next = PULL_EVERY
	var i: int = left[randi() % left.size()]
	var from: Vector2i = ROLLS[i]
	var way := Vector2(player_cell() - from)
	way = way.normalized() if way.length() > 1.0 and way.y > 0.5 else Vector2.DOWN
	var p := Vector2(from)
	while arena.has_point(Vector2i((p + way).round())):
		p += way
	_end = Vector2i(p.round())
	_taut = i
	_strain = 1.5
	warn(line(from + Vector2i.DOWN, _end), 1.5, 0.9, {"color": ROPE, "landed": func(_hit: bool) -> void:
		if _taut != i or duel:
			return
		brakes[i].hide_prompt(false)
		knife.position = Grid.cell_to_world(_free(Vector2i(((Vector2(from) + Vector2(_end)) * 0.5).round())))
		knife.rearm()
		knife.show()})

func _free(c: Vector2i) -> Vector2i:
	return c if Grid.is_walkable(c) else center

func _slacken() -> void:
	_taut = -1
	_stow_knife()
	for i: int in _whole():
		brakes[i].hide_prompt(true)

func _use(_p: QuestPoint, which: int) -> void:
	var i := _taut if which < 0 else which
	if i < 0 or _broken.has(i):
		return
	_broken[i] = true
	brakes[i].spend()
	_slacken()
	say([Lang.t("O cabo chicoteia de volta. O Corretor fica com a corda na mão."), Lang.t("Sobra um rolo."), Lang.t("O último rolo gira em falso.")][_broken.size() - 1])
	stun(1.6)
	expose(OPEN_TIME)
	_next = 0.6

func on_shielded() -> void:
	if duel:
		return
	if _whole().is_empty():
		_start_duel.call_deferred()
	else:
		_next = 1.0

func on_phase(n: int) -> void:
	if duel:
		if n == 3:
			say(Lang.t("“Um nome a menos não muda a conta.” Ele rasga a lista e vem de vez."))
		return
	# Só fecha a guarda enquanto houver rolo para abri-la de novo.
	if not _whole().is_empty():
		shield(true)
		summon("porto_cacador", 1, {"cell": Vector2i(67, 22) if n == 1 else Vector2i(79, 22), "level": 38})
	else:
		_start_duel()

func _start_duel() -> void:
	if duel or _over:
		return
	duel = true
	_slacken()
	shield(false)
	move_boss(BOAT + Vector2i(-2, 0))
	_next = 1.8
	var helm := QuestPoint.new()
	helm.setup("", -1, {"npc": "porto_marejada", "label": "", "verb": ""})
	helm.position = Grid.cell_to_world(BOAT + Vector2i.UP)
	add_child(helm)
	helm.settle()
	points.append(helm)
	_kitchen(false)
	say(Lang.t("Ele corre para o bote azul. Maren já está no leme: “Este passageiro desce aqui.”"))

## Maren não fica em dois lugares: some da cozinha enquanto segura o leme.
func _kitchen(there: bool) -> void:
	for n: Node in get_tree().get_nodes_in_group("npc"):
		if String(n.npc_id) == "porto_marejada_cozinha":
			n.visible = there

func _exit_tree() -> void:
	if duel:
		_kitchen(true)

## Investida: risca a linha e aparece no fim dela.
func _lunge() -> void:
	_next = 3.6 if phase < 3 else 2.9
	var from := boss_cell()
	var way := Vector2(player_cell() - from)
	way = way.normalized() if way.length() > 0.5 else Vector2.LEFT
	var p := Vector2(from)
	for i in 8:
		if arena.has_point(Vector2i((p + way).round())):
			p += way
	var to := Vector2i(p.round())
	var cells := line(from, to)
	if phase >= 3:
		cells += disc(to, 1.5)
	stun(1.0)
	warn(cells, 1.0, 1.0, {"landed": func(_hit: bool) -> void:
		if is_instance_valid(boss) and not boss._dying:
			move_boss(to)})

func auto_play(p: Node2D) -> void:
	if duel or not is_shielded() or _taut < 0:
		return
	# Alterna entre as duas saídas: faca e trava.
	var at: QuestPoint = knife if _broken.size() % 2 == 0 else brakes[_taut]
	if not at.can_interact():
		return
	p._mover.teleport(Grid.cell_to_world(Grid.nearest_free(Grid.world_to_cell(at.position) + Vector2i.DOWN, p)))
	at.interact(p)

# ------------------------------------------------------------------ desenho

func _draw_ropes() -> void:
	if _taut < 0:
		return
	var a := Vector2(ROLLS[_taut] * Grid.TILE) + Vector2(16, 18)
	var b := Vector2(_end * Grid.TILE) + Vector2(16, 16)
	var shake := sin(time * 70.0) * 3.0 * _strain
	var mid := (a + b) * 0.5 + (b - a).normalized().orthogonal() * shake
	for part: Array in [[a, mid], [mid, b]]:
		_ropes.draw_line(part[0] + Vector2(1, 3), part[1] + Vector2(1, 3), Color(0.05, 0.03, 0.1, 0.4), 4.0)
		_ropes.draw_line(part[0], part[1], Color(0.24, 0.14, 0.08), 5.0)
		_ropes.draw_line(part[0], part[1], Color(0.8, 0.64, 0.38), 3.0)
	_ropes.draw_circle(b, 5.0, Color(0.36, 0.38, 0.46))
