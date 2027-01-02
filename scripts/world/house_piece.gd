class_name HousePiece
extends StaticBody2D
## Um móvel colocado na casa do jogador: desenho, colisão, luz e uso.
## Os dados são o próprio dicionário de `Housing.pieces()`.
##
## O nó fica no meio da borda de baixo do móvel. O desenho sai em faixas, uma
## por fileira da base, cada uma com o próprio lugar na ordenação por Y
## (ver depth_order.gd).

const Depth := preload("res://scripts/world/depth_order.gd")

const LABEL_COLOR := Color(0.953, 0.902, 0.769)
static var VERBS := Lang.dict({"sleep": "Dormir", "store": "Abrir", "display": "Expor"})
static var DISPLAYS := Lang.dict({"showcase": "expõe 1 item", "weapon_rack": "expõe 2 armas", "armor_stand": "expõe elmo, armadura e escudo"})

var city: String
var piece: Dictionary
var interact_range := 96.0

var _label := Label.new()
## Área clicável, com o nome do móvel ao passar o mouse.
var _hit := Control.new()
var _shown: Array[Control] = []
var _frame := 0
var _bands: Array[Node2D] = []
## Itens expostos e área de clique: junto da faixa da frente, por cima dela.
var _front := Node2D.new()

func setup(at_city: String, data: Dictionary) -> void:
	city = at_city
	piece = data
	add_to_group("house_furniture")
	InputHints.device().changed.connect(func() -> void:
		if _label.visible:
			_label.text = get_interact_label())
	if not verb().is_empty():
		add_to_group("interactable")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	y_sort_enabled = true
	collision_mask = 0
	collision_layer = 1 if FurnitureArt.info(piece.kind).solid else 0
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	add_child(shape)
	_label.add_theme_color_override("font_color", LABEL_COLOR)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_font_size_override("font_size", 10)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.z_index = 4
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.hide()
	add_child(_label)
	if not verb().is_empty():
		_hit.tooltip_text = "%s · %s" % [Housing.name_of(piece), verb().to_lower()]
		_hit.gui_input.connect(_on_hit_input)
		_front.add_child(_hit)
	set_process(FurnitureArt.info(piece.kind).function == "light")
	refresh()

## Acompanha posição, giro e itens expostos.
func refresh() -> void:
	var rect := Housing.rect_of(piece)
	var size := Vector2(rect.size * Grid.TILE)
	position = Vector2(rect.position * Grid.TILE) + Vector2(size.x / 2, size.y - 1)
	var shape: CollisionShape2D = get_child(0)
	shape.shape.size = size - Vector2(4, 4)
	shape.position = Vector2(0, 1 - size.y / 2)
	_hit.size = size
	_hit.position = Vector2(-size.x / 2, 1 - size.y)
	_label.size = Vector2(160, 14)
	_label.position = Vector2(-80, _corner().y + FurnitureArt.bounds(piece.kind, piece.style, piece.facing).position.y - 16)
	var light := get_node_or_null("Light")
	if light:
		light.free()
	var glow := FurnitureArt.light(piece.kind, piece.style, piece.facing)
	if not glow.is_empty():
		light = DayLight.add_light(self, _corner() + glow.pos, glow.radius, glow.color)
		light.name = "Light"
	_refresh_shown()
	_place_bands(rect)

func _place_bands(rect: Rect2i) -> void:
	while _bands.size() < rect.size.y:
		var node := Node2D.new()
		node.draw.connect(_draw_band.bind(node, _bands.size()))
		_bands.append(node)
		add_child(node)
	if _front.get_parent() == null:
		add_child(_front)
	for i in _bands.size():
		_bands[i].visible = i < rect.size.y
		_bands[i].position.y = Depth.sort_y(Vector2i(rect.end.x - 1, rect.position.y + i)) - position.y
	# No mesmo y da faixa da frente: o empate segue a ordem dos filhos.
	_front.position.y = _bands[rect.size.y - 1].position.y
	move_child(_front, -1)
	_hit.position.y = 1 - rect.size.y * Grid.TILE - _front.position.y
	_redraw()

func _redraw() -> void:
	for node in _bands:
		node.queue_redraw()

## Canto noroeste do móvel em relação ao nó.
func _corner() -> Vector2:
	return Vector2(piece.cell * Grid.TILE) - position

func _draw_band(node: Node2D, row: int) -> void:
	FurnitureArt.draw(node, piece.kind, piece.style, _corner() - node.position, piece.facing, _frame,
		Color.WHITE, FurnitureArt.band(piece.kind, piece.facing, row))

## O desenho sobe por cima das células ao norte de `rect`? As primeiras
## 8 linhas não contam: não chegam a esconder nada.
func hides(rect: Rect2i) -> bool:
	var own := Housing.rect_of(piece)
	var up := -FurnitureArt.bounds(piece.kind, piece.style, piece.facing).position.y - 8.0
	var rows := maxi(ceili(up / Grid.TILE), 0)
	return Rect2i(own.position - Vector2i(0, rows), Vector2i(own.size.x, rows)).intersects(rect)

## Chama da lareira e da luminária. O baú abre enquanto se mexe nele.
func _process(_delta: float) -> void:
	_set_frame(FurnitureArt.flame_frame(piece.kind, piece.cell))

func _set_frame(frame: int) -> void:
	if frame != _frame:
		_frame = frame
		_redraw()

## Itens em exposição: o ícone de cada um, com a descrição ao passar o mouse.
func _refresh_shown() -> void:
	for icon in _shown:
		icon.queue_free()
	_shown.clear()
	var slots := FurnitureArt.slots(piece.kind, piece.facing)
	for i in slots.size():
		if piece.shown[i].is_empty():
			continue
		var icon := ShownItem.new()
		icon.texture = SpriteLookup.for_item(piece.shown[i])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2.ONE * slots[i].size
		icon.position = (slots[i].pos - icon.size / 2).round()
		# O texto só liga a dica. O conteúdo vem de _make_custom_tooltip.
		icon.tooltip_text = piece.shown[i]
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		_hit.add_child(icon)
		_shown.append(icon)

class ShownItem extends TextureRect:
	func _make_custom_tooltip(item_id: String) -> Object:
		return ItemInfo.tooltip(item_id)

# ------------------------------------------------------------------- uso

## "2 × 1 · guarda 20 pilhas".
static func describe(kind: String) -> String:
	var info := FurnitureArt.info(kind)
	var use := Lang.t("decoração")
	match String(info.function):
		"sleep": use = Lang.t("dormir")
		"store": use = Lang.t("guarda %d pilhas") % Housing.storage_of(kind)
		"display": use = DISPLAYS[kind]
		"light": use = Lang.t("ilumina à noite")
	return "%d × %d · %s" % [info.size.x, info.size.y, use]

## O que dá para fazer com o móvel ("" = só decora).
func verb() -> String:
	return VERBS.get(FurnitureArt.info(piece.kind).function, "")

func get_interact_label() -> String:
	var names: Array = piece.shown.filter(func(id): return not id.is_empty()).map(func(id): return ItemDB.get_item(id).get("name", id))
	if names.is_empty():
		return "%s (%s)" % [verb(), InputHints.hint("interact")]
	return "%s (%s)" % [", ".join(names), InputHints.hint("interact")]

func set_near(near: bool) -> void:
	_label.visible = near
	if near:
		_label.text = get_interact_label()

## Só ao lado do móvel, sem contar as diagonais. Entre dois móveis, vale
## aquele para onde o jogador está virado.
func can_interact(player: Node) -> bool:
	var rect := Housing.rect_of(piece)
	var cell := Grid.cell_of(player)
	var ahead: Vector2i = cell + player._facing
	if rect.has_point(ahead):
		return true
	var front := Housing.piece_at(city, ahead)
	if not front.is_empty() and VERBS.has(FurnitureArt.info(front.kind).function):
		return false
	return beside(player)

## O clique diz qual é o móvel: basta estar ao lado, virado para onde for.
func beside(player: Node) -> bool:
	var rect := Housing.rect_of(piece)
	var cell := Grid.cell_of(player)
	return Housing.NEIGHBORS.any(func(dir): return rect.has_point(cell + dir))

func _on_hit_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var player := get_tree().get_first_node_in_group("player")
		if beside(player):
			interact()
			return
		# O item exposto pode cobrir um móvel atrás: o clique passa para ele.
		var cell := Grid.world_to_cell(_hit.get_canvas_transform().affine_inverse() * event.global_position)
		var behind: HousePiece = null
		if not Housing.rect_of(piece).has_point(cell):
			behind = get_tree().get_first_node_in_group("house_world").piece_node(Housing.piece_at(city, cell))
		if behind and not behind.verb().is_empty() and behind.beside(player):
			behind.interact()
		elif GameOptions.click_move:
			var wanted := behind if behind and not behind.verb().is_empty() else self
			player.click_move.use(wanted, wanted.piece.cell)
		else:
			EventBus.toast_requested.emit(Lang.t("Chegue mais perto para usar."))

func interact(_player: Node = null) -> void:
	match String(FurnitureArt.info(piece.kind).function):
		"sleep":
			Bed.try_sleep(get_tree(), piece.cell)
		"store":
			if piece.kind == "chest":
				_set_frame(1)
				EventBus.shop_closed.connect(_set_frame.bind(0), CONNECT_ONE_SHOT)
			Housing.storage_requested.emit(city, piece)
		"display":
			Housing.display_requested.emit(city, piece)
