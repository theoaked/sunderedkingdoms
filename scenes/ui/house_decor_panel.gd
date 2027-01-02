extends CanvasLayer
## Modo de decorar a casa própria. À direita, a lista da mobília: o que está
## na mochila (colocar) e o que já está na casa (mover, recolher). À
## esquerda, a própria casa, com câmera fixa.
##
## Com um móvel na mão, a prévia acompanha o mouse ou anda uma célula por vez
## (setas, WASD, direcional ou analógico). E, Enter, A ou clique coloca; R, X
## ou botão direito gira; Esc ou B desiste. As regras ficam em
## `Housing.place_refusal`; o que impede aparece na faixa de aviso.

const WIDTH := 430.0
const ZOOM := 3.0
const REPEAT_DELAY := 0.32
const REPEAT_EVERY := 0.11
const OK_COLOR := Color(0.35, 0.85, 0.4)
const BAD_COLOR := Color(0.95, 0.3, 0.25)
const DIRS := {"move_up": Vector2i.UP, "move_down": Vector2i.DOWN, "move_left": Vector2i.LEFT, "move_right": Vector2i.RIGHT,
	"ui_up": Vector2i.UP, "ui_down": Vector2i.DOWN, "ui_left": Vector2i.LEFT, "ui_right": Vector2i.RIGHT}

var homes: Node2D
var city := ""
## Móvel na mão: {kind, style, facing, cell} mais `item` (da mochila) ou
## `piece` (mudando de lugar). {} = escolhendo na lista.
var held := {}
var refusal := ""

var _camera := Camera2D.new()
var _player_camera: Camera2D
var _overlay := Node2D.new()
var _panel := PanelContainer.new()
var _title := Label.new()
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _status := Label.new()
var _hint := Label.new()
var _close_button := Button.new()
var _marked := {}
var _dir := Vector2i.ZERO
var _stick := Vector2.ZERO
var _repeat := 0.0
var _hidden_hud: CanvasLayer

func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("house_decor")
	hide()
	_build()
	_overlay.z_index = 6
	_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay.draw.connect(_draw_overlay)
	_overlay.hide()
	homes.add_child.call_deferred(_overlay)
	_camera.enabled = false
	_camera.process_mode = Node.PROCESS_MODE_ALWAYS
	homes.add_child.call_deferred(_camera)

func _build() -> void:
	_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -WIDTH - 12
	_panel.offset_right = -12
	_panel.offset_top = 12
	_panel.offset_bottom = -12
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_title.theme_type_variation = &"TitleLabel"
	_title.text = Lang.t("Decorar a casa")
	box.add_child(_title)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(frame)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	frame.add_child(_scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	_list.set_meta("focus_list", true)
	_scroll.add_child(_list)
	_status.theme_type_variation = &"HeaderLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(0, 50)
	box.add_child(_status)
	_hint.theme_type_variation = &"MutedLabel"
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(0, 64)
	box.add_child(_hint)
	InputHints.bind(_close_button, _write_close)
	InputHints.device().changed.connect(func() -> void:
		if visible:
			_refresh_hint())
	_close_button.pressed.connect(close)
	box.add_child(_close_button)

# --------------------------------------------------------- abrir e fechar

## `item_id`: já começa com este móvel da mochila na mão.
func open(at_city: String, item_id := "") -> void:
	if visible or UIPause.is_blocked(self) or not Housing.owns(at_city):
		return
	city = at_city
	show()
	UIPause.acquire(self)
	var interior: Rect2i = Housing.house(city).interior
	# A casa fica no meio do espaço livre à esquerda do painel.
	_camera.zoom = Vector2(ZOOM, ZOOM)
	_camera.position = Vector2(interior.position * Grid.TILE) + Vector2(interior.size * Grid.TILE) / 2 + Vector2(WIDTH / 2 / ZOOM, 0)
	_player_camera = get_viewport().get_camera_2d()
	_camera.enabled = true
	_camera.make_current()
	_overlay.show()
	_hidden_hud = get_tree().current_scene.get_node_or_null("HUD") as CanvasLayer if get_tree().current_scene else null
	if _hidden_hud:
		_hidden_hud.hide()
	_say("")
	_refresh()
	if item_id.is_empty():
		# Sem móvel nenhum, o foco vai para o botão de fechar.
		UIFocus.focus_first(_list if UIFocus.find_first(_list) else _panel)
	else:
		hold_item(item_id)

func close() -> void:
	if not visible:
		return
	held = {}
	_marked = {}
	hide()
	_overlay.hide()
	_camera.enabled = false
	if is_instance_valid(_player_camera):
		_player_camera.make_current()
	if is_instance_valid(_hidden_hud):
		_hidden_hud.show()
	get_viewport().gui_release_focus()
	UIPause.release(self)

func _exit_tree() -> void:
	# Troca de mapa com o painel aberto (carregar partida).
	if visible and is_instance_valid(_hidden_hud):
		_hidden_hud.show()

# ------------------------------------------------------------------ lista

func _refresh() -> void:
	var memo := UIFocus.remember(_panel)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var bag := _bag_furniture()
	_header(Lang.t("Na mochila"))
	if bag.is_empty():
		_note(Lang.t("Nenhum móvel. A carpintaria da cidade vende mobília."))
	for id: String in bag:
		var item := ItemDB.get_item(id)
		var row := _row(id, String(item.name) + ("  x%d" % bag[id] if bag[id] > 1 else ""), HousePiece.describe(item.kind))
		row.add_child(_button(Lang.t("Colocar"), "bag:" + id, id, hold_item.bind(id)))
	var placed := Housing.pieces(city)
	_header(Lang.t("Na casa"))
	if placed.is_empty():
		_note(Lang.t("A casa está vazia."))
	for i in placed.size():
		var piece: Dictionary = placed[i]
		var id := Housing.item_of(piece)
		var row := _row(id, Housing.name_of(piece), _content_text(piece))
		row.add_child(_button(Lang.t("Mover"), "move:%d" % i, id, hold_piece.bind(piece), piece))
		row.add_child(_button(Lang.t("Recolher"), "pick:%d" % i, id, pick_up.bind(piece), piece))
	UIFocus.restore(_panel, memo)
	_refresh_hint()

func _bag_furniture() -> Dictionary:
	var out := {}
	for slot: Dictionary in _inventory().slots:
		if not slot.is_empty() and ItemDB.get_item(slot.item_id).get("type") == "furniture":
			out[slot.item_id] = int(out.get(slot.item_id, 0)) + int(slot.count)
	return out

func _content_text(piece: Dictionary) -> String:
	if Housing.storage_of(piece.kind) > 0:
		return Lang.t("%d / %d espaços usados") % [Housing.used_slots(piece), Housing.storage_of(piece.kind)]
	var inside := Housing.contents(piece)
	if inside.is_empty():
		return HousePiece.describe(piece.kind)
	return ", ".join(inside.map(func(e): return ItemDB.get_item(e.item_id).name))

func _header(text: String) -> void:
	var label := Label.new()
	label.theme_type_variation = &"HeaderLabel"
	label.text = text
	_list.add_child(label)

func _note(text: String) -> void:
	var label := Label.new()
	label.theme_type_variation = &"MutedLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	_list.add_child(label)

func _row(id: String, title: String, sub: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var icon := TextureRect.new()
	icon.texture = SpriteLookup.for_item(id)
	icon.custom_minimum_size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", -4)
	row.add_child(texts)
	for text in [title, sub]:
		var label := ItemLabel.new()
		label.item_id = id
		label.text = text
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if text == sub:
			label.theme_type_variation = &"MutedLabel"
		texts.add_child(label)
	_list.add_child(row)
	return row

func _button(text: String, key: String, id: String, action: Callable, piece := {}) -> Button:
	var button := ItemButton.new()
	button.text = text
	button.item_id = id
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIFocus.set_key(button, key)
	button.pressed.connect(action)
	# O móvel da linha escolhida aparece contornado na casa.
	button.item_hovered.connect(func(_id):
		_marked = piece
		_overlay.queue_redraw())
	return button

# ------------------------------------------------------------- na mão

func hold_item(id: String) -> void:
	var item := ItemDB.get_item(id)
	var interior: Rect2i = Housing.house(city).interior
	_hold({"item": id, "kind": item.kind, "style": item.style, "facing": Housing.FACINGS[0],
		"cell": interior.position + interior.size / 2 - Vector2i.ONE})
	_first_free_spot()

func hold_piece(piece: Dictionary) -> void:
	_hold({"piece": piece, "kind": piece.kind, "style": piece.style, "facing": piece.facing, "cell": piece.cell})

func _hold(data: Dictionary) -> void:
	held = data
	_marked = {}
	_dir = Vector2i.ZERO
	get_viewport().gui_release_focus()
	_fade_held(true)
	_update_held()
	_refresh_hint()

## A prévia já nasce num lugar livre, se houver, encostada ao norte.
func _first_free_spot() -> void:
	var interior: Rect2i = Housing.house(city).interior
	for c in Housing._cells(interior):
		if Housing.place_refusal(city, held.kind, c, held.facing).is_empty():
			held.cell = c
			break
	_update_held()

func release_held() -> void:
	if held.is_empty():
		return
	_fade_held(false)
	# O foco volta para a linha do móvel que estava na mão.
	var key := "bag:" + String(held.item) if held.has("item") else "move:%d" % Housing.index_of(city, held.piece)
	held = {}
	_say("")
	_refresh()
	_focus_key(key)
	_overlay.queue_redraw()

## O móvel que está sendo levado some do lugar antigo.
func _fade_held(on: bool) -> void:
	if held.has("piece"):
		var node: HousePiece = homes.piece_node(held.piece)
		if node:
			node.modulate.a = 0.25 if on else 1.0

func move_to(cell: Vector2i) -> void:
	var interior: Rect2i = Housing.house(city).interior
	var size := FurnitureArt.size(held.kind, held.facing)
	cell = cell.clamp(interior.position, interior.end - size)
	if cell != held.cell:
		held.cell = cell
		_update_held()

func rotate_held() -> void:
	var next := Housing.FACINGS.find(held.facing) + 1
	held.facing = Housing.FACINGS[next % Housing.FACINGS.size()]
	move_to(held.cell)
	_update_held()

func _update_held() -> void:
	refusal = Housing.place_refusal(city, held.kind, held.cell, held.facing, held.get("piece", {}))
	_say(refusal if not refusal.is_empty() else Lang.t("Cabe aqui."), refusal.is_empty())
	_overlay.queue_redraw()

func confirm() -> void:
	refusal = Housing.move(city, held.piece, held.cell, held.facing) if held.has("piece") \
		else Housing.place(city, held.item, held.cell, held.facing)
	if not refusal.is_empty():
		_say(refusal, false)
		_overlay.queue_redraw()
		return
	release_held()
	GameAudio.play_fx("chest", -8)

func pick_up(piece: Dictionary) -> void:
	var problem := Housing.pick_up(city, piece)
	_marked = {}
	_say(problem, false)
	_refresh()
	_overlay.queue_redraw()

func _focus_key(key: String) -> void:
	for button in _list.find_children("*", "Button", true, false):
		if button.get_meta("focus_key", "") == key:
			UIFocus.grab_deferred(button)
			return
	UIFocus.focus_first(_list)

func _say(text: String, good := true) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", Color("2e6b1e") if good else Color("b0281a"))

func _write_close() -> void:
	_close_button.text = InputHints.adapt(Lang.t("Pronto (Esc / B)") if held.is_empty() else Lang.t("Desistir (Esc / B)"))

func _refresh_hint() -> void:
	_scroll.modulate.a = 1.0 if held.is_empty() else 0.45
	_write_close()
	if held.is_empty():
		_hint.text = Lang.t("Escolha um móvel na lista ou clique nele dentro da casa.")
	else:
		_hint.text = InputHints.pick(Lang.t("Setas, WASD ou mouse: mover\nE / clique: colocar · R / botão direito: girar"),
			Lang.t("Direcional: mover\nA: colocar · X: girar"))

# ---------------------------------------------------------------- entrada

## Em _input porque os móveis têm área clicável própria e o foco da lista
## não pode andar junto com a prévia.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouse:
		_mouse_input(event)
		return
	if held.is_empty():
		return
	if event.is_action_pressed("ui_cancel"):
		release_held()
	elif event is InputEventJoypadMotion:
		_stick_input(event)
	elif event.is_echo():
		pass
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		confirm()
	elif _is_rotate(event):
		rotate_held()
	else:
		for action: String in DIRS:
			if event.is_action_pressed(action):
				_start_step(DIRS[action])
				break
			if event.is_action_released(action) and _dir == DIRS[action]:
				_dir = Vector2i.ZERO
	get_viewport().set_input_as_handled()

func _is_rotate(event: InputEvent) -> bool:
	return (event is InputEventKey and event.pressed and event.physical_keycode == KEY_R) \
		or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X)

func _stick_input(event: InputEventJoypadMotion) -> void:
	if event.axis == JOY_AXIS_LEFT_X:
		_stick.x = event.axis_value
	elif event.axis == JOY_AXIS_LEFT_Y:
		_stick.y = event.axis_value
	else:
		return
	var dir := Vector2i.ZERO
	if _stick.length() > 0.5:
		dir = Vector2i(int(signf(_stick.x)), 0) if absf(_stick.x) > absf(_stick.y) else Vector2i(0, int(signf(_stick.y)))
	if dir != _dir:
		_start_step(dir)

func _start_step(dir: Vector2i) -> void:
	_dir = dir
	_repeat = REPEAT_DELAY
	if dir != Vector2i.ZERO:
		move_to(held.cell + dir)

func _process(delta: float) -> void:
	if not visible or held.is_empty() or _dir == Vector2i.ZERO:
		return
	_repeat -= delta
	if _repeat <= 0.0:
		_repeat = REPEAT_EVERY
		move_to(held.cell + _dir)

func _mouse_input(event: InputEventMouse) -> void:
	if _panel.get_global_rect().has_point(event.position):
		return
	var cell := Grid.world_to_cell(_overlay.get_canvas_transform().affine_inverse() * event.position)
	if held.is_empty():
		var piece := Housing.piece_at(city, cell)
		if event is InputEventMouseMotion:
			if not is_same(piece, _marked):
				_marked = piece
				_overlay.queue_redraw()
			return
		if event is InputEventMouseButton:
			if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not piece.is_empty():
				hold_piece(piece)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		# O cursor segura o móvel pelo meio.
		move_to(cell - (FurnitureArt.size(held.kind, held.facing) - Vector2i.ONE) / 2)
	elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		confirm()
	elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		rotate_held()
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

# --------------------------------------------------------------- desenho

func _draw_overlay() -> void:
	if city.is_empty():
		return
	var interior: Rect2i = Housing.house(city).interior
	for c in Housing._cells(interior):
		_overlay.draw_rect(Rect2(Vector2(c * Grid.TILE) + Vector2(0.5, 0.5), Vector2(31, 31)), Color(1, 1, 1, 0.16), false, 1)
	if not _marked.is_empty():
		# Por cima de tudo: o móvel pode estar atrás de um mais alto.
		FurnitureArt.draw(_overlay, _marked.kind, _marked.style, Vector2(_marked.cell * Grid.TILE), _marked.facing)
		_overlay.draw_rect(_pixels(Housing.rect_of(_marked)).grow(1), Color(1.0, 0.85, 0.4), false, 2)
	if held.is_empty():
		return
	var area := Rect2i(held.cell, FurnitureArt.size(held.kind, held.facing))
	var color := OK_COLOR if refusal.is_empty() else BAD_COLOR
	_overlay.draw_rect(_pixels(area), Color(color, 0.35))
	FurnitureArt.draw(_overlay, held.kind, held.style, Vector2(held.cell * Grid.TILE), held.facing, 0,
		Color.WHITE if refusal.is_empty() else Color(1.0, 0.6, 0.55))
	_overlay.draw_rect(_pixels(area), color, false, 2)

func _pixels(area: Rect2i) -> Rect2:
	return Rect2(Vector2(area.position * Grid.TILE), Vector2(area.size * Grid.TILE))

func _inventory() -> Inventory:
	return get_tree().get_first_node_in_group("player").get_node("Inventory") as Inventory
