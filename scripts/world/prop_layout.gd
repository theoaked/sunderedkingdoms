extends RefCounted
## Coordenadas de missão e de leitura são locais de chegada. O objeto
## ocupa um vizinho acessível, preservando o marcador e os saves antigos.
const SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN]
var reserved := {}
var solid := {}
var customers := {}
var overhang: Array[Vector2i] = []
var objects: TileMapLayer
var relief: Node
var map_id: String

func _keep(entry: Dictionary, key := "cell") -> void:
	if entry.has(key) and entry.get("map", "overworld") == map_id:
		reserved[FinaleMap.place(map_id, entry[key])] = true

func anchors(id_map: String) -> Dictionary:
	map_id = id_map
	for id: String in Story.lore():
		_keep(Story.entry(id))
	for entry: Dictionary in StoryWorld.cast().values():
		_keep(entry)
	for id: String in QuestDB.all_ids():
		for step: Dictionary in QuestDB.steps(id):
			if step.get("map", "overworld") != map_id:
				continue
			_keep(step)
			_keep(step, "to")
			for key in ["points", "options"]:
				for point: Dictionary in step.get(key, []):
					if point.has("cell"):
						reserved[FinaleMap.place(map_id, point.cell)] = true

	return reserved

func arrange(world: Node) -> Array:
	anchors(world.map_id)
	objects = world.get_ground().get_node_or_null("../Objects")
	relief = world.get_node_or_null("OverworldRelief")
	var points: Array[QuestPoint] = []
	for node: Node in world.get_tree().get_nodes_in_group("quest_point"):
		if not world.is_ancestor_of(node) or node.is_queued_for_deletion() or not node.visible:
			continue
		var point := node as QuestPoint
		reserved[point.anchor_cell] = true
		# Portas e peças das lutas têm coordenadas e colisões no roteiro.
		if point is LorePoint or point.get_parent() is QuestWorld and not point.is_living():
			points.append(point)
	for group in ["npc", "interactable", "map_exit", "spawn_point", "player", "ground_pickup"]:
		for node: Node in world.get_tree().get_nodes_in_group(group):
			if node is Node2D and not node is QuestPoint and (node.is_visible_in_tree() or group == "ground_pickup"):
				var cell := Grid.world_to_cell(node.global_position)
				reserved[cell] = true
				if group == "interactable":
					customers[cell] = true
	var town := world.get_node_or_null("TownLife")
	if town:
		reserved.merge(town._claimed)
		for walker in town._people:
			for stop in walker.stops:
				reserved[stop] = true
	var homes := world.get_node_or_null("Homes")
	if homes:
		for sign: Node2D in homes._signs.values():
			reserved[Grid.world_to_cell(sign.global_position)] = true
	if relief:
		for center in relief.fountains:
			_fountain_base(center)
		reserved.merge(relief.prop_overhang)
	for point in points:
		var key := point._relic()
		overhang.clear()
		if not key.is_empty():
			overhang = QuestPoint.Relics.overhang(QuestPoint.Relics.bounds(key))
		elif not point.info.has("npc") and not point._is_mount():
			var f := point._frame()
			overhang = QuestPoint.Relics.overhang(Rect2(16-f.anchor[0], 32-f.anchor[1], f.rect[2], f.rect[3]))
		var at := _choose(point)
		point.position = Grid.cell_to_world(at)
		point.sort_prop()
		reserved[at] = true
		if at != point.anchor_cell:
			solid[at] = true
			if key in ["fountain", "sol_font"]:
				_fountain_base(at)
			for d in overhang:
				reserved[at+d] = true
	return solid.keys()

# Só a bacia ocupa o chão. Preserve as casas de acesso e os caminhos.
func _fountain_base(center: Vector2i) -> void:
	var extent := overhang
	overhang = []
	for side in [Vector2i.LEFT, Vector2i.RIGHT]:
		if _safe(center + side):
			solid[center + side] = true
	overhang = extent

func _free(c: Vector2i) -> bool:
	return not solid.has(c) and Grid.is_walkable(c)

# Se os vizinhos caminháveis continuam ligados sem passar pelo centro,
# a peça não corta uma rua, entrada, corredor ou caminho de escolta.
func _safe(c: Vector2i) -> bool:
	if reserved.has(c) or not _free(c) or Grid.is_occupied(c):
		return false
	if objects and objects.get_cell_source_id(c) != -1:
		return false
	if relief and (relief._displays.has(c) or relief._court_props.has(c) or relief._passages.has(c)):
		return false
	for d in overhang:
		var edge := c+d
		if customers.has(edge) or solid.has(edge) or (objects and objects.get_cell_source_id(edge) != -1):
			return false
		if relief and (relief._displays.has(edge) or relief._court_props.has(edge) or relief.prop_overhang.has(edge)):
			return false
	var neighbors: Array[Vector2i] = []
	for d in SIDES:
		# Não ocupe o último lugar de atendimento junto a um NPC ou baú.
		if customers.has(c+d) and not SIDES.any(func(side: Vector2i) -> bool:
				return side != -d and _free(c+d+side)):
			return false
		if _free(c+d):
			neighbors.append(c+d)
		# Nem o único lado livre de um móvel.
		elif objects and objects.get_cell_source_id(c+d) != -1 and not SIDES.any(func(side: Vector2i) -> bool:
				return side != -d and _free(c+d+side)):
			return false
	if neighbors.is_empty():
		return false
	if neighbors.size() == 1:
		return true
	var seen := {c: true}
	var queue := [neighbors[0]]
	seen[neighbors[0]] = true
	while not queue.is_empty():
		var here: Vector2i = queue.pop_back()
		for d in SIDES:
			var next: Vector2i = here+d
			if not seen.has(next) and Grid.cell_distance(next,c) <= 2 and _free(next):
				seen[next] = true
				if seen.has_all(neighbors):
					return true
				queue.append(next)
	return seen.has_all(neighbors)

func _choose(p: QuestPoint) -> Vector2i:
	var anchor := p.anchor_cell
	var last := Grid.world_to_cell(p.position)
	if last != anchor and _free(p.approach_cell) and _safe(last):
		reserved[p.approach_cell] = true
		return last
	p.approach_cell = anchor
	for d in Grid.DIRS8:
		var candidate: Vector2i = anchor+d
		if d.x and d.y and not (_free(anchor+Vector2i(d.x,0)) or _free(anchor+Vector2i(0,d.y))):
			continue
		if _safe(candidate):
			return candidate
	# Em becos muito estreitos, procure pela própria rua a partir do
	# marcador. Não atravesse paredes nem mude o alcance da interação.
	var queue := [anchor]
	var seen := {anchor: true}
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		for d in SIDES:
			var next: Vector2i = here+d
			if seen.has(next) or Grid.cell_distance(anchor,next) > 9 or not _free(next):
				continue
			if _safe(next):
				reserved[here] = true
				p.approach_cell = here
				return next
			seen[next] = true
			queue.append(next)
	return anchor
