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
##    `ground` (opcional): efeito de data/vfx.json que marca o chão.
##  - Enquanto recupera, a criatura não anda nem ataca.
##  - Atordoar, matar ou mandar a criatura de volta para casa cancela.

## GOLPE QUE ALCANÇA (`reach` em data/mobs.json, estilo em data/swings.json):
## um golpe pesado que sai de longe, contra quem só foge.
##  - "charge": investida em linha até o alvo e `past` células além.
##  - "pounce": salto que cai na célula do alvo e nas quatro em volta.
##  - "pull": cordão reto que arrasta o jogador para perto.
## Começa só com o alvo entre `min` e `max` células, à vista e dentro da tela
## mais fechada (`SCREEN`), e um de cada vez (`TOGETHER`). Errou: recupera
## por `miss`, a hora de revidar.

const Tether := preload("res://scripts/vfx/tether.gd")
## Metade da tela no menor campo de visão (15 × 8 células), com folga.
const SCREEN := Vector2i(6, 4)
## Intervalo mínimo entre dois golpes que alcançam, de qualquer criatura (s).
const TOGETHER := 1.1
const FLY_SPEED := 14.0 * Grid.TILE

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
## Golpe que alcança: dados ({} = a criatura não tem), recarga e se é o atual.
var reach: Dictionary
var _reach_cd := randf_range(0.3, 2.0)
var _reaching := false
## Voo da investida ou do salto: a criatura sai da grade até o golpe cair.
var _fly_from := Vector2.ZERO
var _fly_to := Vector2.ZERO
var _fly_time := 0.0
var _flying := false
static var _last_reach := -INF

func _init(who: Node2D, info: Dictionary, far := {}) -> void:
	_owner = who
	config = info
	reach = far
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

func is_reaching() -> bool:
	return _reaching

## No ar, quem move o corpo é o golpe, e não a grade.
func is_flying() -> bool:
	return _flying

func rest(delta: float) -> void:
	_reach_cd = maxf(0.0, _reach_cd - delta)

## Começa o golpe que alcança, se der. A criatura está parada no centro da célula.
func try_reach(target: Node2D) -> bool:
	if reach.is_empty() or _reach_cd > 0.0 or _owner.is_slowed():
		return false
	var now := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	if now < _last_reach:
		_last_reach = -INF
	if now - _last_reach < TOGETHER:
		return false
	var from: Vector2i = _owner.get_cell()
	var to := Grid.cell_of(target)
	var d := (to - from).abs()
	var far := Grid.cell_distance(from, to)
	if far < int(reach.min) or far > int(reach.max) or d.x > SCREEN.x or d.y > SCREEN.y or not Grid.has_line_of_sight(from, to):
		return false
	var cells := _reach_cells(from, to)
	if cells.is_empty():
		return false
	_last_reach = now
	_reach_cd = float(reach.cooldown)
	_target = target
	_shaken = false
	_heavy = true
	_reaching = true
	_windup = float(reach.windup)
	_aim = target.global_position - _owner.global_position
	_fly_from = _owner.global_position
	_fly_to = Grid.cell_to_world(cells[-1] if reach.kind == "charge" else to)
	_fly_time = 0.0 if reach.kind == "pull" else clampf(_fly_from.distance_to(_fly_to) / FLY_SPEED, 0.18, 0.4)
	_owner._visual_call("play_windup", [_aim, _windup, true])
	_announce(cells, float(reach.power))
	return true

func _reach_cells(from: Vector2i, to: Vector2i) -> Array:
	if reach.kind == "pounce":
		return [to, to + Vector2i.UP, to + Vector2i.DOWN, to + Vector2i.LEFT, to + Vector2i.RIGHT]
	var d := to - from
	if reach.kind == "pull":
		# Só em linha reta: é o que dá para arrastar pela grade.
		if d.x != 0 and d.y != 0:
			return []
		d = d.sign()
		var out: Array = []
		for i in range(1, int(reach.max) + 1):
			if not Grid.is_walkable(from + d * i):
				break
			out.append(from + d * i)
		return out
	var cells: Array = []
	var steps := maxi(absi(d.x), absi(d.y))
	for i in range(1, steps + int(reach.get("past", 1)) + 1):
		var c := from + Vector2i((Vector2(d) * i / steps).round())
		if not Grid.is_walkable(c):
			break
		cells.append(c)
	return cells

func start(target: Node2D) -> void:
	_reaching = false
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
	_announce(_cells(String(heavy.get("area", "front")), int(heavy.get("depth", 1))), float(heavy.power))

## Marca o chão, muda a cor da criatura e toca o aviso.
func _announce(cells: Array, power: float) -> void:
	_mark = _warnings().add(cells, _windup, power)
	var visual := _owner.get_node_or_null("Visual") as CanvasItem
	if visual:
		VisualTint.put(visual, TINT_ID, HEAVY_TINT)
	if _target.is_in_group("player"):
		Dodge.teach()
	GameAudio.at("windup", _owner.global_position, 3)

func tick(delta: float) -> void:
	if _windup <= 0.0:
		_recover = maxf(0.0, _recover - delta)
		return
	_windup -= delta
	if _heavy:
		_marks.tick(delta, func(_item: Dictionary) -> void: pass)
	if _reaching and _fly_time > 0.0 and _windup <= _fly_time:
		_fly()
	if _windup <= 0.0:
		_land()

## A chegada coincide com o fim do aviso.
func _fly() -> void:
	if not _flying:
		_flying = true
		_owner._visual_call("play_leap", [_fly_to - _fly_from, _fly_time, 26.0 if reach.kind == "pounce" else 3.0])
		VFX.spawn("dash_dust", _fly_from, {"dir": _fly_from - _fly_to})
		GameAudio.at("dodge", _fly_from, -6, .8)
	_owner.global_position = _fly_from.lerp(_fly_to, clampf(1.0 - _windup / _fly_time, 0.0, 1.0))

func cancel() -> void:
	if _windup > 0.0:
		_owner._visual_call("cancel_windup")
	_windup = 0.0
	_recover = 0.0
	_flying = false
	_clear_mark()

## Segundos até este golpe leve acertar `who`. INF = não está na mira.
func light_left(who: Node2D) -> float:
	return _windup if _windup > 0.0 and not _heavy and not _shaken and who == _target and _reaches(who) else INF

func shake(who: Node2D) -> void:
	if who == _target:
		_shaken = true

func _land() -> void:
	_windup = 0.0
	_flying = false
	var times: Dictionary = reach if _reaching else (config.heavy if _heavy else config)
	_recover = float(times.get("recover", 0.0))
	var cells: Array = _mark.get("cells", [])
	_clear_mark()
	if _heavy and times.has("ground") and not cells.is_empty():
		_hit_ground(String(times.ground), cells)
	var victims: Array[Node2D] = []
	if _heavy:
		for group in ["player", "ally"]:
			for n in _owner.get_tree().get_nodes_in_group(group):
				if n is Node2D and Grid.world_to_cell(n.global_position) in cells:
					victims.append(n)
	elif not _shaken and is_instance_valid(_target) and _target.is_inside_tree() and (_beside(_target) or _lunge()):
		_aim = _target.global_position - _owner.global_position
		victims.append(_target)
	if _reaching:
		_settle(victims)
	_owner.swing_hit(_aim, victims, float(times.get("power", 1.0)), _heavy)

## Fim do golpe que alcança: quem errou fica exposto, e o cordão arrasta.
func _settle(victims: Array[Node2D]) -> void:
	var caught := victims.filter(func(v: Node2D) -> bool: return not v.get_node("Stats").invulnerable)
	if caught.is_empty():
		_recover = float(reach.get("miss", _recover))
	if reach.kind != "pull":
		return
	var cord := Tether.new()
	cord.from = _owner
	cord.ink = Color(String(reach.get("cord", "c8b48c")))
	cord.reach = _owner.global_position + _aim.normalized() * float(reach.max) * Grid.TILE
	for who: Node2D in caught:
		if who.has_method("start_dash"):
			var gap := Grid.cell_of(who) - Vector2i(_owner.get_cell())
			who.start_dash(maxi(absi(gap.x), absi(gap.y)) - 1, 14.0, false, -gap.sign())
			cord.to = who
	_owner.get_parent().add_child(cord)

## O golpe de uma criatura grande marca o chão no meio das células atingidas.
func _hit_ground(fx: String, cells: Array) -> void:
	var middle := Vector2.ZERO
	for c: Vector2i in cells:
		middle += Grid.cell_to_world(c) / cells.size()
	VFX.spawn(fx, middle, {"radius": 34.0 if cells.size() < 6 else 48.0})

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
		var under := map.get_node_or_null("GroundMarks")
		map.move_child(_marks, under.get_index() + 1 if under else 0)
		# A fração de pixel os desenha depois do relevo e das manchas do chão.
		_marks.global_position = Vector2(0, 0.02 if map.y_sort_enabled else 0.0)
	return _marks
