extends RefCounted
## Golpe corpo a corpo em três tempos: prepara, bate e recupera. Só para
## criaturas com `swing` em data/mobs.json, que cita um estilo de
## data/swings.json ou traz o próprio bloco; as outras batem na hora.
##
##   "swing": {"windup": 0.3, "recover": 0.2,
##     "heavy": {"every": 4, "windup": 0.6, "recover": 0.8, "power": 2.0, "area": "front", "depth": 2}}
##
##  - Leve: só a pose. A criatura avança um passo atrás de quem se afastou só
##    um; dois passos, uma esquiva ou deixá-la lenta fazem o golpe errar.
##  - Pesado, um a cada `every`: marca o chão e acerta quem estiver nas
##    células marcadas, jogador ou aliado. `area`: "cell" (a do alvo),
##    "front" (três à frente, `depth` fileiras) "line" (reta de `depth`
##    células) ou "around" (as oito em volta).
##    Vale a posição do corpo: começar um passo no último instante não salva.
##  - Enquanto recupera, a criatura não anda nem ataca.
##  - Atordoar, matar ou mandar a criatura de volta para casa cancela.

const Warnings := preload("res://scripts/combat/ground_warnings.gd")
const Dodge := preload("res://scripts/player/dodge.gd")
const VisualTint := preload("res://scripts/visual/visual_tint.gd")
const TINT_ID := "windup"
## Só o pesado muda de cor: distingue os dois pela pose e pela luz.
const HEAVY_TINT := Color(1.5, 0.85, 0.6)
## Velocidade do passo do golpe leve (px/s).
const LUNGE_SPEED := 8.0 * Grid.TILE

var config: Dictionary
## Contagem até o próximo pesado.
var _count := 0
var _owner: Node2D
var _target: Node2D
var _aim := Vector2.ZERO
var _windup := 0.0
var _recover := 0.0
var _heavy := false
## O alvo esquivou durante a preparação: o golpe leve erra.
var _shaken := false
var _mark: Dictionary = {}
var _marks: Warnings

func _init(who: Node2D, info: Dictionary) -> void:
	_owner = who
	config = info
	who.tree_exiting.connect(func() -> void:
		cancel()
		if is_instance_valid(_marks):
			_marks.queue_free())

## Preparando ou recuperando: não pensa nem anda.
func busy() -> bool:
	return _windup > 0.0 or _recover > 0.0

func is_winding_up() -> bool:
	return _windup > 0.0

func is_heavy() -> bool:
	return _heavy

func start(target: Node2D) -> void:
	_target = target
	_shaken = false
	_aim = target.global_position - _owner.global_position
	var heavy: Dictionary = config.get("heavy", {})
	_count += 1
	_heavy = not heavy.is_empty() and _count >= int(heavy.every)
	if _heavy:
		_count = 0
	var times := heavy if _heavy else config
	_windup = float(times.windup)
	_owner._visual_call("play_windup", [_aim, _windup, _heavy])
	if not _heavy:
		return
	_mark = _warnings().add(_cells(String(heavy.get("area", "front")), int(heavy.get("depth", 1))), _windup, float(heavy.power))
	var visual := _owner.get_node_or_null("Visual") as CanvasItem
	if visual:
		VisualTint.put(visual, TINT_ID, HEAVY_TINT)
	if target.is_in_group("player"):
		Dodge.teach()
	GameAudio.at("heavy", _owner.global_position, -5, 0.6)

func tick(delta: float) -> void:
	if _windup <= 0.0:
		_recover = maxf(0.0, _recover - delta)
		return
	_windup -= delta
	if _heavy:
		_marks.tick(delta, func(_item: Dictionary) -> void: pass)
	if _windup <= 0.0:
		_land()

func cancel() -> void:
	if _windup > 0.0:
		_owner._visual_call("cancel_windup")
	_windup = 0.0
	_recover = 0.0
	_clear_mark()

## Segundos até este golpe leve acertar `who`. INF = não está na mira.
func light_left(who: Node2D) -> float:
	return _windup if _windup > 0.0 and not _heavy and not _shaken and who == _target and _reaches(who) else INF

func shake(who: Node2D) -> void:
	if who == _target:
		_shaken = true

func _land() -> void:
	_windup = 0.0
	var times: Dictionary = config.heavy if _heavy else config
	_recover = float(times.get("recover", 0.0))
	var cells: Array = _mark.get("cells", [])
	_clear_mark()
	var victims: Array[Node2D] = []
	if _heavy:
		for group in ["player", "ally"]:
			for n in _owner.get_tree().get_nodes_in_group(group):
				if n is Node2D and Grid.world_to_cell(n.global_position) in cells:
					victims.append(n)
	elif not _shaken and is_instance_valid(_target) and _target.is_inside_tree() and (_beside(_target) or _lunge()):
		_aim = _target.global_position - _owner.global_position
		victims.append(_target)
	_owner.swing_hit(_aim, victims, float(times.get("power", 1.0)), _heavy)

func _beside(who: Node2D) -> bool:
	return Grid.cell_distance(_owner.get_cell(), Grid.cell_of(who)) <= 1

func _reaches(who: Node2D) -> bool:
	return _beside(who) or _lunge_dir(who) != Vector2i.ZERO

## Passo que deixa a criatura ao lado de `who`. ZERO = não há.
func _lunge_dir(who: Node2D) -> Vector2i:
	if _owner.is_slowed():
		return Vector2i.ZERO
	var from: Vector2i = _owner.get_cell()
	var to := Grid.cell_of(who)
	for d: Vector2i in Grid.DIRS8:
		if Grid.cell_distance(from + d, to) <= 1 and Grid.can_step(from, d, _owner):
			return d
	return Vector2i.ZERO

func _lunge() -> bool:
	var d := _lunge_dir(_target)
	return d != Vector2i.ZERO and _owner.lunge(d, LUNGE_SPEED)

func _cells(area: String, depth: int) -> Array:
	var c: Vector2i = _owner.get_cell()
	var d := Grid.cell_of(_target) - c
	var at := Grid.DIRS8_RING.find(d)
	if area == "around" or at < 0:
		return Grid.DIRS8.map(func(o: Vector2i) -> Vector2i: return c + o)
	if area == "cell":
		return [c + d]
	if area == "line":
		return range(1, depth + 1).map(func(i: int) -> Vector2i: return c + d * i)
	var cells: Array = []
	for row in depth:
		for i in [-1, 0, 1]:
			var cell: Vector2i = c + d * row + Grid.DIRS8_RING[posmod(at + i, 8)]
			if not cell in cells:
				cells.append(cell)
	return cells

func _clear_mark() -> void:
	if _mark.is_empty():
		return
	if is_instance_valid(_marks):
		_marks.remove(_mark)
	_mark = {}
	var visual := _owner.get_node_or_null("Visual") as CanvasItem
	if visual:
		VisualTint.drop(visual, TINT_ID)

## No mapa, e não na criatura: as células não se mexem com ela.
func _warnings() -> Warnings:
	if not is_instance_valid(_marks):
		_marks = Warnings.new()
		var map := _owner.get_parent() as Node2D
		# Por baixo das criaturas. No mundo aberto, ordenado por altura, só o
		# z garante isso; nas masmorras o piso já está em z negativo.
		_marks.z_index = -1 if map.y_sort_enabled else 0
		map.add_child(_marks)
		map.move_child(_marks, 0)
		_marks.global_position = Vector2.ZERO
	return _marks
