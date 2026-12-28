extends Node2D
## Moradores sem colisão física. A ronda segue as mesmas ruas caminháveis do
## jogador, com paradas junto às portas e nas praças. Apenas a vizinhança anda.
const PERSON := preload("res://scenes/npcs/npc.tscn")
const STYLES := {"forest":"bastiao", "plains":"altarrubra", "desert":"solmorto", "snow":"fortefrio"}
static var TITLES := Lang.dict({"runner":"Mensageiro", "baker":"Padeira", "grower":"Feirante", "watch":"Sentinela", "patrol":"Guarda da ronda"})
const RANGE_SQ := 1152.0 * 1152.0
const SCAN := 0.25

class Walker:
	var actor: NPC
	var visual: CharacterVisual
	var stops: Array[Vector2i] = []
	var next := 1
	var path: Array[Vector2i] = []
	var timer := 0.0
	var speed := 42.0
	var target: Vector2i
	var waiting := 0.0

var _people: Array[Walker] = []
## Quem está perto do jogador, revisto a cada SCAN segundos.
var _nearby: Array[Walker] = []
var _scan_left := 0.0
var _claimed := {}
var _player: Node2D

func _ready() -> void:
	y_sort_enabled = true
	var layout: Dictionary = Lang.json("res://data/world_layout.json", false)
	for place: Dictionary in layout.settlements:
		if place.type == "village":
			_add(place,"runner",[[0,6],[-8,0],[-1,2],[0,-6]])
			_add(place,"grower",[[8,-4],[8,0],[1,-2],[0,-6]])
			_add(place,"baker",[[-8,4],[-8,0],[1,0],[8,4]])
		elif place.type in ["city","port"]:
			_city(place)
	# Por último para preservar os IDs dos moradores já existentes.
	for place: Dictionary in layout.settlements:
		for person: Dictionary in layout.npcs.get(place.id, []):
			if person.id == "court_" + place.id:
				_honor_guard(place, person.at)
				_quartermaster(place, person, false)
			elif person.id == "market_guilda_" + place.id:
				_quartermaster(place, person, true)

func _quartermaster(place: Dictionary, host: Dictionary, guild: bool) -> void:
	# Balcão ao lado do mestre da guilda ou na ala direita do salão do trono.
	var cell := Vector2i(place.cell[0], place.cell[1]) + Vector2i(host.at[0], host.at[1])
	cell += Vector2i.RIGHT if guild else Vector2i(3, 2)
	var npc := PERSON.instantiate() as NPC
	npc.npc_id = "rank_" + host.id
	npc.npc_name = Lang.t("Intendente da guilda") if guild else Lang.t("Intendente da corte")
	npc.shop_id = npc.npc_id
	npc.dialogue_id = npc.npc_id
	npc.position = Grid.cell_to_world(cell)
	add_child(npc)
	if guild:
		# Na guilda os dois balcões dividem a mesma parede de três células.
		npc.name_label.text = Lang.t("Intendente")
		npc.name_label.position.x += 25

func _honor_guard(place: Dictionary, throne: Array) -> void:
	# Um passo à frente do trono, com três casas livres no centro.
	for side in [-1, 1]:
		var guard := _add(place, "watch", [[throne[0] + 2 * side, throne[1] + 1]])
		guard.npc_name = Lang.t("Guarda da corte")
		guard.dialogue_id = "honor_guard_" + place.id + ("_w" if side < 0 else "_e")

## Rondas a partir do centro da praça (planta em build_overworld.gd). A ordem
## e os papéis dão o id de cada morador, citado no elenco e nas falas.
func _city(place: Dictionary) -> void:
	for side in [-1,1]:
		_add(place,"watch",[[-32+side*3,-18]])
		_add(place,"watch",[[side*2,-36]])
	_add(place,"patrol",[[-42,-18],[-20,-18],[-20,-3],[-42,-3]])
	_add(place,"patrol",[[-17,-27],[35,-27],[35,-14],[-17,-17]])
	_add(place,"patrol",[[16,0],[0,0],[0,-26],[-17,-27],[-32,0]])
	_add(place,"baker",[[-38,-3],[-24,-13],[-26,-3]])
	_add(place,"grower",[[-26,-9],[-20,0],[-5,0]])
	_add(place,"runner",[[0,-24],[8,-17],[-11,-17],[0,-10]])
	_add(place,"grower",[[18,-27],[8,-27],[9,-17],[21,-14]])
	_add(place,"runner",[[-11,-27],[-18,-22],[-11,-17],[-1,-27]])
	_add(place,"baker",[[0,6],[10,0],[2,-17],[8,-26]])
	_add(place,"runner",[[0,-12],[-2,0],[0,12],[-14,0]])
	for side in [-1,1]:
		_add(place,"watch",[[side*2,32]])
	_add(place,"patrol",[[-37,31],[34,31],[0,31],[0,12]])
	_add(place,"baker",[[-18,31],[-28,16],[0,31],[0,12]])
	_add(place,"grower",[[33,12],[8,20],[1,14],[17,11]])
	_add(place,"runner",[[0,24],[-20,16],[-12,31],[20,30]])

func _add(place: Dictionary, role: String, points: Array) -> NPC:
	var home := Vector2i(place.cell[0],place.cell[1])
	var style: String = STYLES[place.biome] if place.type == "village" else place.id
	var w := Walker.new()
	for point in points:
		w.stops.append(home + Vector2i(point[0],point[1]))
	w.target = w.stops[0]
	w.timer = 0.17 * (_people.size() % 13)
	w.speed = 58.0 if role == "runner" else (48.0 if role == "patrol" else 36.0)
	var npc := PERSON.instantiate() as NPC
	npc.npc_id = "%s_%s_%d" % [place.id,role,_people.size()]
	npc.npc_name = TITLES[role]
	# Cada lugar pode ter costumes próprios: folk_<papel>_<lugar>.
	var local := "folk_%s_%s" % [role, place.id]
	npc.dialogue_id = local if DialogueDB.has_dialogue(local) else "folk_" + role
	npc.set_meta("appearance_id", "folk_" + role + "_" + style)
	npc.set_meta("resident", role)
	npc.set_meta("place", place.id)
	npc.position = Grid.cell_to_world(w.target)
	add_child(npc)
	w.actor = npc
	w.visual = npc.get_node("Visual")
	w.visual.set_process(false)
	_claimed[w.target] = w
	_people.append(w)
	return npc

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if not _player:
			return
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = SCAN
		_nearby.clear()
		for w in _people:
			var nearby := _player.global_position.distance_squared_to(w.actor.global_position) < RANGE_SQ
			if nearby != w.visual.is_processing():
				w.visual.set_process(nearby)
			if nearby and w.stops.size() > 1:
				_nearby.append(w)
	for w in _nearby:
		_walk(w, delta)

func _walk(w: Walker, delta: float) -> void:
	var dest := Grid.cell_to_world(w.target)
	if w.actor.position != dest:
		w.visual.set_motion(w.actor.position.direction_to(dest) * w.speed)
		w.actor.position = w.actor.position.move_toward(dest, w.speed * delta)
		return
	w.timer -= delta
	if w.timer > 0:
		w.visual.set_motion(Vector2.ZERO)
		return
	if w.path.is_empty():
		var stop := w.stops[w.next]
		w.next = (w.next + 1) % w.stops.size()
		w.path = Grid.find_path(w.target,stop,null,true)
		if not w.path.is_empty():
			w.path.pop_front()
		if w.path.is_empty():
			w.visual.set_motion(Vector2.ZERO)
			w.timer = 1.0
			return
	var step := w.path[0]
	if not Grid.is_walkable(step):
		w.path.clear()
		return
	# Espere quem cruza a rua. Se o caminho continuar ocupado, desvie
	# pela lateral sem atravessar outra pessoa ou sair da área segura.
	if _claimed.has(step) or Grid.is_occupied(step):
		w.waiting += 0.25
		if w.waiting >= 4.0:
			# Um jogador parado na próxima parada pode fechar uma rua estreita.
			w.path.clear()
			w.waiting = 0.0
			return
		if w.waiting < 1.0 or not _sidestep(w, step):
			w.visual.set_motion(Vector2.ZERO)
			w.timer = 0.25
			return
		step = w.path[0]
	w.waiting = 0.0
	_claimed.erase(w.target)
	_claimed[step] = w
	w.target = w.path.pop_front()
	if w.path.is_empty():
		w.timer = 1.3 if w.actor.get_meta("resident") == "patrol" else 3.5

func _sidestep(w: Walker, step: Vector2i) -> bool:
	if w.path.size() < 2:
		return false
	var dir := step - w.target
	var right := Vector2i(-dir.y, dir.x)
	for offset: Vector2i in [right, -right]:
		var side := w.target + offset
		if not _available(side):
			continue
		var after := w.path[1]
		if after == step + offset:
			w.path.pop_front()
		elif after == step + dir and _available(step + offset) and _available(after + offset):
			w.path.pop_front()
			w.path.push_front(after + offset)
			w.path.push_front(step + offset)
		else:
			continue
		w.path.push_front(side)
		return true
	return false

func _available(cell: Vector2i) -> bool:
	return not _claimed.has(cell) and Grid.can_enter(cell) and WorldRegions.is_safe(WorldRegions.region_at("overworld", cell))
