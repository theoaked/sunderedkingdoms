extends FinaleFight
## A Padeira de Palha (cap. 39). Ela varre toda migalha de volta para o cofre.
## A cada varrida, abrigue-se atrás de uma mesa baixa e, quando ela passa,
## libere uma porção. Com as crianças servidas a palha se abre: apague a brasa
## antes que ela volte ao forno, ou a palha se fecha e pede mais uma porção.

const TABLES := [Vector2i(-6, 1), Vector2i(0, 3), Vector2i(6, 1)]
const EMBER := Vector2i(0, -5)
const GOLD := Color(1.0, 0.84, 0.3)
const BROOM := Color(1.0, 0.62, 0.2)
const SWEEP := 2.0
const RETURN := 13.0

var _need := 3
var _fed := 0
var _tables: Array = []
var _served: Array = []
var _ember: QuestPoint
var _next := 2.5
var _sweeping := false
var _back := 0.0
var _burn := 5.0

func phases() -> Array: return [0.6, 0.3]

## As duas células atrás de cada mesa, onde a vassoura não alcança.
func shelters() -> Array:
	var out: Array = []
	for t: Vector2i in TABLES:
		out.append_array([center + t + Vector2i(0, 1), center + t + Vector2i(-1, 1), center + t + Vector2i(1, 1)])
	return out

func on_start() -> void:
	for i in TABLES.size():
		var p := add_point(center + TABLES[i], "cups", Lang.t("Liberar uma porção"), Lang.t("Mesa baixa"), _on_table.bind(i))
		_tables.append(p)
	_close(3)
	say(Lang.t("Ela varre tudo para o cofre. Abrigue-se atrás das mesas baixas!"))

func on_phase(_n: int) -> void:
	_close(2)
	summon("final_cao_cinza", 1)
	say(Lang.t("A palha se fecha. Faltam duas porções!"))

func _close(portions: int) -> void:
	shield(true)
	_need = portions
	_fed = 0
	_served.clear()
	_back = 0.0
	_next = 1.5
	_clear_tables()
	_drop_ember()

func _drop_ember() -> void:
	if is_instance_valid(_ember):
		points.erase(_ember)
		_ember.queue_free()
	_ember = null

## Vazias até a próxima varrida: as mesas ficam à vista, são o abrigo.
func _clear_tables() -> void:
	for p: QuestPoint in _tables:
		p.spend()

func on_tick(delta: float) -> void:
	if is_shielded():
		_next -= delta
		if _next <= 0.0 and not _sweeping:
			_sweep()
	elif _back > 0.0:
		_back -= delta
		if _back <= 0.0:
			move_boss(center + EMBER + Vector2i(0, 1))
			_close(1)
			say(Lang.t("Ela voltou ao forno e a palha se fechou. Falta uma porção!"))
	_burn -= delta
	if _burn <= 0.0:
		_burn = 5.0 - 0.6 * phase
		# Brasas caem onde você está; mais tarde, também em linha.
		warn(disc(player_cell(), 1.0), 1.1, 0.9)
		if phase >= 2:
			warn(line(boss_cell(), player_cell()), 1.2, 1.0)

## A vassoura varre a sala inteira, menos atrás das mesas.
func _sweep() -> void:
	_sweeping = true
	_clear_tables()
	var safe := shelters()
	var cells: Array = []
	for y in range(arena.position.y, arena.end.y):
		for c: Vector2i in row(y):
			if not c in safe:
				cells.append(c)
	warn(safe, SWEEP, 0.0, {"color": GOLD})
	warn(cells, SWEEP, 1.4, {"color": BROOM, "landed": func(_hit: bool) -> void: _swept()})

func _swept() -> void:
	_sweeping = false
	_next = 5.0
	if not is_shielded():
		return
	for i in _tables.size():
		if not i in _served:
			_tables[i].rearm()
	say(Lang.t("A vassoura passou. Libere uma porção!"))

func _on_table(_p: QuestPoint, i: int) -> void:
	if not is_shielded():
		return
	_served.append(i)
	_fed += 1
	# Uma porção por varrida: a próxima vem logo.
	_clear_tables()
	_next = minf(_next, 1.0)
	if _fed < _need:
		say(Lang.t("Ouve-se mastigar. Faltam %d.") % (_need - _fed))
		return
	shield(false)
	stun(4.0)
	_back = RETURN
	_ember = add_point(center + EMBER, "campfire", Lang.t("Apagar a brasa"), Lang.t("Brasa da palha"), _on_ember, 1.0)
	say(Lang.t("A palha se abriu. Ataque, e apague a brasa antes que ela volte ao forno!"))

func _on_ember(_p: QuestPoint) -> void:
	_drop_ember()
	_back = 0.0
	stun(3.0)
	say(Lang.t("A brasa apagou. Ela não tem para onde voltar!"))

func on_end() -> void:
	say(Lang.t("O avental cai vazio. Em volta das mesas, os bancos se arrastam para mais perto."))

func auto_play(p: Node2D) -> void:
	if _sweeping:
		if not player_cell() in shelters():
			p._mover.teleport(Grid.cell_to_world(Grid.nearest_free(shelters()[3], p)))
		return
	var goal: QuestPoint = _ember if is_instance_valid(_ember) else null
	if is_shielded():
		for t: QuestPoint in _tables:
			if t.can_interact():
				goal = t
				break
	if goal == null or not goal.can_interact():
		return
	var at := Grid.nearest_free(Grid.world_to_cell(goal.global_position), p)
	if player_cell() != at and Grid.cell_distance(player_cell(), at) > 1:
		p._mover.teleport(Grid.cell_to_world(at))
	goal.interact(p)
