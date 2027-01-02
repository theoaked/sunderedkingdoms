extends Node2D
## Casas do jogador no mapa aberto: placas, móveis colocados, aviso na tela
## e modo de decorar. Criado por game_map.gd.

const Art := preload("res://scripts/world/architecture.gd")
const Depth := preload("res://scripts/world/depth_order.gd")
const SIGN_RANGE := 64.0

var decor: CanvasLayer
var _signs := {}
var _pieces := {}
## Tapetes: sempre abaixo dos móveis e dos pés, acima do piso.
var _rugs := Node2D.new()
var _spot := DecorSpot.new()
var _prompt := preload("res://scenes/ui/house_prompt.gd").new()
var _near: HousePiece

func _ready() -> void:
	add_to_group("house_world")
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rugs.z_index = -1
	add_child(_rugs)
	_spot.homes = self
	add_child(_spot)
	add_child(_prompt)
	_prompt.pressed.connect(func(): open_decor())
	decor = preload("res://scenes/ui/house_decor_panel.gd").new()
	decor.homes = self
	add_child(decor)
	add_child(preload("res://scenes/ui/house_display_panel.gd").new())
	Housing.changed.connect(_on_changed)
	Housing.furnished.connect(sync)
	_on_changed("")

func _on_changed(_city: String) -> void:
	for city: String in Housing.CITIES:
		sync(city)
		if _signs.has(city):
			_signs[city].free()
			_signs.erase(city)
		if not Housing.house(city).is_empty():
			_signs[city] = _make_sign(Housing.house(city).sign)

## Cria, atualiza e remove os nós que mudaram.
func sync(city: String) -> void:
	var before: Array = _pieces.get(city, [])
	var after: Array = []
	for piece: Dictionary in Housing.pieces(city):
		var node: HousePiece = null
		for old: HousePiece in before:
			if is_same(old.piece, piece):
				node = old
		if node:
			node.refresh()
			before.erase(node)
		else:
			node = HousePiece.new()
			(_rugs if piece.kind == "rug" else self).add_child(node)
			node.setup(city, piece)
		after.append(node)
	for old: HousePiece in before:
		old.queue_free()
		if old == _near:
			_near = null
	_pieces[city] = after

func piece_node(piece: Dictionary) -> HousePiece:
	for city: String in _pieces:
		for node: HousePiece in _pieces[city]:
			if is_same(node.piece, piece):
				return node
	return null

func _make_sign(cell: Vector2i) -> Node2D:
	var node := Node2D.new()
	node.position = Vector2(cell.x * Grid.TILE + 16, Depth.sort_y(cell))
	var objects := get_parent().get_node_or_null("OverworldTiles/Objects") as TileMapLayer
	if objects == null or objects.get_cell_source_id(cell) < 0:
		node.draw.connect(func(): Art.draw_item(node, Vector2(cell * Grid.TILE) - node.position, "signpost", Art.style_for(cell)))
	add_child(node)
	return node

func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var city := home_of(player)
	_spot.position = player.global_position
	var near: HousePiece = null
	if not city.is_empty():
		near = player.find_interactable_near(player.global_position, -1.0) as HousePiece
	if near != _near:
		if _near:
			_near.set_near(false)
		_near = near
	if _near:
		_near.set_near(true)
	if not city.is_empty():
		_see_behind(city, player)
		_prompt.show_home(_near == null)
		return
	for place: String in _signs:
		if _signs[place].global_position.distance_to(player.global_position) <= SIGN_RANGE:
			_prompt.show_sign(HouseDeed.sign_text(place))
			return
	_prompt.hide()

## Móvel alto fica translúcido quando cobre o jogador ou o móvel em uso.
func _see_behind(city: String, player: Node2D) -> void:
	var body := Rect2i(Grid.cell_of(player), Vector2i.ONE)
	for node: HousePiece in _pieces.get(city, []):
		var covers := node.hides(body) or (_near and _near != node and node.hides(Housing.rect_of(_near.piece)))
		node.modulate.a = 0.45 if covers else 1.0

## Casa do jogador em que ele está ("" = nenhuma).
func home_of(player: Node) -> String:
	var city := Housing.house_at(Grid.cell_of(player))
	return city if Housing.owns(city) else ""

func open_decor(item_id := "") -> void:
	var city := home_of(get_tree().get_first_node_in_group("player"))
	if not city.is_empty():
		_prompt.hide()
		decor.open(city, item_id)

## Interagir longe de qualquer móvel com uso abre o modo de decorar.
class DecorSpot extends Node2D:
	var homes: Node2D
	var interact_range := 24.0

	func _ready() -> void:
		add_to_group("interactable")

	func can_interact(player: Node) -> bool:
		var city: String = homes.home_of(player)
		return not city.is_empty() and not homes._pieces.get(city, []).any(
			func(node: HousePiece): return not node.verb().is_empty() and node.can_interact(player))

	func get_interact_label() -> String:
		return Lang.t("Decorar")

	func interact(_player: Node = null) -> void:
		homes.open_decor()
