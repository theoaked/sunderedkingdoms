class_name RoadEvents
extends Node2D
## Encontros ao acaso nas estradas e cidades: patrulhas, assaltantes,
## destroços, mercadores, músicos... Um por vez, filho do GameMap do mundo
## aberto. Aqui ficam o ritmo, a escolha e os lugares; cada encontro é uma
## classe de road_event_kinds.gd, com pesos e falas em data/road_events.json.
##
## Nada tem célula fixa: a estrada é achada pelos tiles do chão em volta do
## jogador, então o mapa pode ser gerado de novo à vontade.
##
## Ritmo: o relógio só anda com o jogador numa estrada ou cidade, e mais
## depressa a cavalo (`pace`), para dar os mesmos encontros por caminho; cada tipo
## aparece uma vez por dia do jogo e o dia tem no máximo MAX_PER_DAY. O save
## guarda só isso; um encontro em curso some ao carregar.

const DATA_PATH := "res://data/road_events.json"
const LAYOUT_PATH := "res://data/world_layout.json"
const Kinds := preload("res://scripts/world/road_event_kinds.gd")
const TICK := 0.25
const MAX_PER_DAY := 8
## Segundos até o primeiro encontro, entre um e outro, e depois de um que o
## jogador nem viu.
const FIRST := Vector2(75, 150)
const GAP := Vector2(140, 280)
const MISSED := Vector2(45, 90)
const RETRY := 12.0
## Sem apanhar nem ter inimigo perto por tanto tempo.
const CALM := 8.0
const QUIET := 9
## Meia tela, em células (1280 × 720, visão em 100%), e a folga para surgir fora dela.
const VIEW := Vector2i(17, 11)
## Até onde ir pelas ruas, além da borda da tela.
const PAST_VIEW := 18
## Células entre uma cidade ou vila e o primeiro encontro hostil.
const TOWN_GAP := 10
const STREETS := ["paving", "road_", "sandstone_floor", "dirt", "snow_path", "dock"]
const STYLES := {"forest": "bastiao", "plains": "altarrubra", "desert": "solmorto", "snow": "fortefrio"}

## Nos testes por script o acaso fica desligado; quem quer, liga.
static var enabled := not "--script" in OS.get_cmdline_args()
static var _data: Dictionary = {}
static var _state: Dictionary = {}

var current: RefCounted
var player: Node2D
var _cities: Array = []
var _ground: TileMapLayer
var _calm := 0.0
var _heading := Vector2.ZERO
var _last_cell := Vector2i.ZERO
var _memo_key: Array = []
var _memo: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		_data = Lang.json(DATA_PATH)
		_data.erase("_doc")
	return _data

# ------------------------------------------------------------------ save

static func state() -> Dictionary:
	if _state.is_empty():
		reset()
	return _state

static func reset() -> void:
	_state = {"wait": randf_range(FIRST.x, FIRST.y), "day": GameClock.day(), "seen": []}

static func serialize() -> Dictionary:
	return state().duplicate(true)

static func deserialize(saved: Dictionary) -> void:
	reset()
	if saved.has("seen"):
		_state.day = int(saved.get("day", 1))
		_state.seen = Array(saved.seen).map(func(id: Variant) -> String: return String(id))
		_state.wait = maxf(FIRST.x, float(saved.get("wait", 0.0)))

# ------------------------------------------------------------------ diálogo

static func page(npc: NPC) -> Dictionary:
	var event: RefCounted = npc.get("event")
	if event == null or event.over:
		return {"lines": ["..."], "choices": [{"label": Lang.t("Até logo."), "action": "close"}]}
	event.talking = true
	return event.page(String(npc.get("role")))

static func choose(npc: NPC, arg: Variant) -> bool:
	var event: RefCounted = npc.get("event")
	return event != null and not event.over and event.choose(String(npc.get("role")), String(arg))

# ------------------------------------------------------------------ ciclo

func _ready() -> void:
	add_to_group("road_events")
	y_sort_enabled = true
	var layout: Dictionary = Lang.json(LAYOUT_PATH, false)
	for place: Dictionary in layout.settlements:
		_cities.append({"id": place.id, "name": place.name, "type": place.type, "cell": Vector2i(place.cell[0], place.cell[1])})
	EventBus.player_damaged.connect(func(_amount: int, _source: Node) -> void: _calm = 0.0)
	EventBus.player_died.connect(clear)
	EventBus.dialogue_closed.connect(_on_dialogue_closed)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	GameClock.time_skipped.connect(func(_hours: float) -> void: clear())
	var timer := Timer.new()
	timer.timeout.connect(_tick)
	add_child(timer)
	timer.start(TICK)

func _tick() -> void:
	player = get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not Grid.has_map() or WorldManager.current_map_id != "overworld":
		return
	_calm += TICK
	_watch_heading()
	if current:
		current.step(TICK)
		if current.over:
			_finish()
		return
	if not enabled:
		return
	var place := place_kind()
	if place.is_empty():
		return
	var now := state()
	if now.day != GameClock.day():
		now.day = GameClock.day()
		now.seen = []
	now.wait -= TICK * pace()
	if now.wait > 0.0 or now.seen.size() >= MAX_PER_DAY or not _quiet():
		return
	now.wait = RETRY
	for id in _draw_order(place):
		if start(id):
			return

func _watch_heading() -> void:
	var cell := Grid.cell_of(player)
	if cell != _last_cell:
		_heading = (_heading * 0.8 + Vector2(cell - _last_cell).limit_length(1.0)).limit_length(1.0)
		_last_cell = cell

## Montado e andando, o jogador cobre mais estrada por segundo.
func pace() -> float:
	return 1.0 + Riding.of(player).bonus() if on_the_move() else 1.0

func on_the_move() -> bool:
	var riding := Riding.of(player)
	return riding != null and riding.is_mounted() and _heading.length() > 0.5

## Onde o jogador está para os encontros: "road", "city" ou "".
func place_kind() -> String:
	var cell := Grid.cell_of(player)
	var region := WorldRegions.region_at("overworld", cell)
	if WorldRegions.is_safe(region):
		return "city" if town_of(cell).type in ["city", "port"] and near_street(cell) != Vector2i.MAX else ""
	return "road" if open_road(region) and near_street(cell) != Vector2i.MAX else ""

## À vista da muralha ou da cerca: ninguém arma emboscada ali.
func near_town(cell: Vector2i) -> bool:
	for y in [-1, 0, 1]:
		for x in [-1, 0, 1]:
			if WorldRegions.is_safe(WorldRegions.region_at("overworld", cell + Vector2i(x, y) * TOWN_GAP)):
				return true
	return false

func open_road(region: Dictionary) -> bool:
	var id := String(region.get("id", ""))
	return not id.is_empty() and STYLES.has(WorldRegions.biome(region)) \
		and not ["ow_camp", "ow_ruin", "ow_pass"].any(func(p: String) -> bool: return id.begins_with(p))

## Nada acontecendo com o jogador que um encontro atrapalhe.
func _quiet() -> bool:
	if _calm < CALM or get_tree().paused or WorldManager.is_changing() or player.stats.is_dead:
		return false
	for e: Node in get_tree().get_nodes_in_group("enemy"):
		if e is Node2D and not Enemy.node_is_calm(e) and Grid.cell_distance(Grid.cell_of(e), Grid.cell_of(player)) <= QUIET:
			return false
	return not quest_busy()

## Escolta, defesa ou caça de missão em curso neste mapa.
func quest_busy() -> bool:
	var quests := get_parent().get_node_or_null("QuestWorld") as QuestWorld
	if quests == null:
		return false
	return quests._live.values().any(func(live: Dictionary) -> bool:
		return live.fight or is_instance_valid(live.escort) or is_instance_valid(live.get("prey")))

func _draw_order(place: String) -> Array[String]:
	var pool := {}
	var period := GameClock.period()
	var level: int = player.stats.level
	var weak: bool = player.stats.hp < player.stats.max_hp * 0.5
	var region := WorldRegions.region_at("overworld", Grid.cell_of(player))
	var walls := near_town(Grid.cell_of(player))
	for id: String in data():
		var info: Dictionary = data()[id]
		var weight := float(info.weight[period])
		if info.place != place or weight <= 0.0 or id in state().seen or level < int(info.get("min_level", 1)):
			continue
		if info.get("hostile", false) and (weak or walls or WorldRegions.level_range(region).x > level + 6):
			continue
		pool[id] = weight
	var out: Array[String] = []
	while not pool.is_empty():
		var pick := randf() * float(pool.values().reduce(func(a: float, b: float) -> float: return a + b))
		for id: String in pool:
			pick -= pool[id]
			if pick <= 0.0 or id == pool.keys()[-1]:
				out.append(id)
				pool.erase(id)
				break
	return out

## Começa o encontro `id`. false se o lugar não serve.
func start(id: String) -> bool:
	if current != null:
		return false
	player = get_tree().get_first_node_in_group("player") as Node2D
	var event: RefCounted = Kinds.make(id)
	event.setup(self, id, data()[id])
	if not event.start():
		event.clear()
		return false
	current = event
	return true

func _finish() -> void:
	current.finish()
	var now := state()
	var span := GAP if current.met else MISSED
	if current.met and not current.id in now.seen:
		now.seen.append(current.id)
	now.wait = randf_range(span.x, span.y)
	current = null

## Some com o encontro na hora (morte, viagem, sono).
func clear() -> void:
	if current:
		current.clear()
		_finish()

func _on_dialogue_closed() -> void:
	if current and current.talking:
		current.talking = false
		current.closed.call_deferred()

func _on_enemy_killed(enemy: Node, _xp: int) -> void:
	if current and enemy in current.mobs:
		current.killed(enemy)

# ------------------------------------------------------------------ lugares

func town_of(cell: Vector2i) -> Dictionary:
	return _nearest(cell, _cities)

## Cidade com corte mais perto: de onde vêm patrulhas e uniformes.
func court_of(cell: Vector2i) -> Dictionary:
	return _nearest(cell, _cities.filter(func(c: Dictionary) -> bool: return Reputation.CITIES.has(c.id)))

func _nearest(cell: Vector2i, places: Array) -> Dictionary:
	var best: Dictionary = {}
	for c: Dictionary in places:
		if best.is_empty() or Vector2(c.cell - cell).length_squared() < Vector2(best.cell - cell).length_squared():
			best = c
	return best

func street(cell: Vector2i) -> bool:
	if not is_instance_valid(_ground):
		_ground = get_parent().get_node_or_null("OverworldTiles/Ground")
		if _ground == null:
			return false
	var tile := _ground.get_cell_tile_data(cell)
	if tile == null:
		return false
	var name_here := String(tile.get_custom_data("name"))
	return STREETS.any(func(p: String) -> bool: return name_here.begins_with(p)) and Grid.is_walkable(cell)

func near_street(cell: Vector2i, radius := 3) -> Vector2i:
	for r in radius + 1:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) == r and street(cell + Vector2i(x, y)):
					return cell + Vector2i(x, y)
	return Vector2i.MAX

## Rua ligada ao ponto mais próximo do jogador: célula -> passos.
func streets(reach := 0) -> Dictionary:
	if reach == 0:
		reach = _sight().x + PAST_VIEW
	var from := near_street(Grid.cell_of(player))
	if from == Vector2i.MAX:
		return {}
	# Escolher um lugar pergunta isto muitas vezes no mesmo quadro.
	var key := [from, reach, Engine.get_process_frames()]
	if key == _memo_key:
		return _memo
	var steps := {from: 0}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if steps[c] >= reach:
			continue
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not steps.has(c + d) and street(c + d):
				steps[c + d] = steps[c] + 1
				queue.append(c + d)
	_memo_key = key
	_memo = steps
	return steps

## Células visíveis para cada lado. Telas 21:9 e 4:3 mostram mais mapa.
func _sight() -> Vector2i:
	var wider := player.get_viewport_rect().size / Vector2(1280, 720)
	return Vector2i((Vector2(VIEW) * GameOptions.view / 100.0 * wider).ceil())

func hidden(cell: Vector2i, spare := 0) -> bool:
	var off := (cell - Grid.cell_of(player)).abs()
	var seen := _sight()
	return off.x > seen.x + spare or off.y > seen.y + spare

## Trecho de rua fora da tela, de preferência para onde o jogador vai.
## `safe`: dentro da cidade; senão, na estrada aberta.
func far_street(safe := false, near := 12, far := 26) -> Vector2i:
	var ahead: Array[Vector2i] = []
	var others: Array[Vector2i] = []
	# As distâncias foram pensadas para meia tela de 12 células.
	far += maxi(0, _sight().x - 12)
	var me := Grid.cell_of(player)
	var map := streets()
	for c: Vector2i in map:
		if map[c] < near or map[c] > far or not hidden(c, 2) or not Grid.can_enter(c):
			continue
		(ahead if Vector2(c - me).normalized().dot(_heading) > 0.35 else others).append(c)
	# Quem passa a galope não volta para ver o que ficou para trás.
	if on_the_move():
		others.clear()
	# Região só para quem é sorteado: perguntar por todas as células pesa.
	for pool: Array[Vector2i] in [ahead, others]:
		pool.shuffle()
		for c in pool:
			var region := WorldRegions.region_at("overworld", c)
			if WorldRegions.is_safe(region) == safe and (safe or open_road(region)):
				return c
	return Vector2i.MAX

## Beira de estrada livre perto de `road`: fora do leito, com `width`
## células seguidas para uma carroça ou para os destroços.
func roadside(road: Vector2i, width := 1) -> Vector2i:
	var best := Vector2i.MAX
	for r in range(1, 5):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c := road + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != r or best != Vector2i.MAX:
					continue
				var free := true
				for i in width:
					var at := c + Vector2i(i, 0)
					free = free and Grid.can_enter(at) and not street(at) and Grid.can_enter(at + Vector2i.DOWN)
					# Nada alto logo atrás de uma carroça.
					free = free and (width == 1 or Grid.is_walkable(at + Vector2i.UP) and Grid.is_walkable(at + 2 * Vector2i.UP))
				# A beira pode cair dentro do terreno de uma vila: ali o nível é outro.
				free = free and WorldRegions.is_safe(WorldRegions.region_at("overworld", c)) == WorldRegions.is_safe(WorldRegions.region_at("overworld", road))
				if free and Grid.find_path(c + Vector2i.DOWN, road, null, true).size() in range(1, 12):
					best = c
		if best != Vector2i.MAX:
			break
	return best

## Células livres em volta de `center`, a pé dele.
func ring(center: Vector2i, count: int, near := 1, far := 4) -> Array[Vector2i]:
	var steps := {center: 0}
	var queue: Array[Vector2i] = [center]
	var found: Array[Vector2i] = []
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if steps[c] >= near and Grid.can_enter(c):
			found.append(c)
		if steps[c] >= far:
			continue
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not steps.has(c + d) and Grid.is_walkable(c + d):
				steps[c + d] = steps[c] + 1
				queue.append(c + d)
	found.shuffle()
	while found.size() < count:
		found.append(center)
	return found.slice(0, count)

## Rua que se afasta do jogador a partir de `from`, para sair de cena.
func way_out(from: Vector2i) -> Array[Vector2i]:
	var me := Grid.cell_of(player)
	var map := streets(_sight().x + PAST_VIEW + 6)
	var best := Vector2i.MAX
	var score := -INF
	for c: Vector2i in map:
		if not hidden(c):
			continue
		# Longe do jogador, mas sem precisar passar por ele.
		var value := Vector2(c - me).length() - Vector2(c - from).length() * 0.7
		if value > score:
			score = value
			best = c
	if best == Vector2i.MAX:
		return []
	return Grid.find_path(from, best, null, true)
