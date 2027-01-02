extends CanvasLayer
## Escolhe o que fica exposto num mostrador, suporte de armas ou estande de
## armadura. Abre com `Housing.display_requested`. Cada espaço do móvel tem
## uma seção: o item atual (retirar) e os da mochila que servem (expor).

static var SLOT_NAMES := Lang.dict({
	"showcase": ["Em exposição"],
	"weapon_rack": ["Arma da esquerda", "Arma da direita"],
	"armor_stand": ["Elmo", "Armadura", "Escudo"],
})

var _city := ""
var _piece := {}
var _root := PanelContainer.new()
var _title := Label.new()
var _list := VBoxContainer.new()
var _details := ItemDetails.new()

func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("house_display")
	hide()
	_build()
	Housing.display_requested.connect(open)

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_root.offset_left = -450
	_root.offset_right = 450
	_root.offset_top = -290
	_root.offset_bottom = 290
	add_child(_root)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_root.add_child(box)
	_title.theme_type_variation = &"TitleLabel"
	box.add_child(_title)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(cols)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(frame)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	frame.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_list.set_meta("focus_list", true)
	scroll.add_child(_list)
	_details.custom_minimum_size = Vector2(320, 0)
	_details.set_hint(Lang.t("O item exposto sai da mochila e fica à vista na sala. Itens de missão não podem ser expostos."))
	cols.add_child(_details)
	var row := HBoxContainer.new()
	box.add_child(row)
	var hint := Label.new()
	hint.theme_type_variation = &"MutedLabel"
	InputHints.bind(hint, func() -> void: hint.text = InputHints.pick(Lang.t("Clique: expor ou retirar · Esc: fechar"), Lang.t("A: expor ou retirar · B: fechar")))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(hint)
	var close_button := Button.new()
	InputHints.bind(close_button, func() -> void: close_button.text = InputHints.adapt(Lang.t("Fechar (Esc)")))
	close_button.pressed.connect(close)
	row.add_child(close_button)

func open(city: String, piece: Dictionary) -> void:
	if visible or UIPause.is_blocked(self):
		return
	_city = city
	_piece = piece
	_title.text = Housing.name_of(piece)
	show()
	UIPause.acquire(self)
	# A mesma tecla que abre fecharia o painel em seguida.
	get_viewport().set_input_as_handled()
	_details.clear()
	_refresh()
	UIFocus.focus_first(_root)

func close() -> void:
	if not visible:
		return
	_piece = {}
	hide()
	get_viewport().gui_release_focus()
	UIPause.release(self)

func _refresh() -> void:
	var memo := UIFocus.remember(_root)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for slot in _piece.shown.size():
		var header := Label.new()
		header.theme_type_variation = &"HeaderLabel"
		header.text = SLOT_NAMES[_piece.kind][slot]
		_list.add_child(header)
		var current: String = _piece.shown[slot]
		if not current.is_empty():
			_row(current, Lang.t("exposto agora"), Lang.t("Retirar"), "slot:%d" % slot, _show.bind(slot, ""))
		var options := _options(slot)
		for id: String in options:
			_row(id, Lang.t("na mochila"), Lang.t("Expor"), "slot:%d:%s" % [slot, id], _show.bind(slot, id))
		if current.is_empty() and options.is_empty():
			var empty := Label.new()
			empty.theme_type_variation = &"MutedLabel"
			empty.text = Lang.t("Nada na mochila serve aqui.")
			_list.add_child(empty)
	UIFocus.restore(_root, memo)
	_details.refresh()

func _options(slot: int) -> Array:
	var out: Array = []
	for entry: Dictionary in _inventory().slots:
		if not entry.is_empty() and entry.item_id not in out and Housing.can_show(_piece, slot, entry.item_id):
			out.append(entry.item_id)
	out.sort_custom(func(a: String, b: String): return ItemDB.sort_before(a, b, "type"))
	return out

func _row(id: String, sub: String, text: String, key: String, action: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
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
	var title := ItemLabel.new()
	title.item_id = id
	title.text = ItemDB.get_item(id).name
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_color_override("font_color", Color(ItemDB.tier_color(id)))
	title.item_hovered.connect(func(item): _details.show_item(item))
	texts.add_child(title)
	var note := Label.new()
	note.theme_type_variation = &"MutedLabel"
	note.text = sub
	texts.add_child(note)
	var button := ItemButton.new()
	button.text = text
	button.item_id = id
	button.custom_minimum_size = Vector2(96, 0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIFocus.set_key(button, key)
	button.item_hovered.connect(func(item): _details.show_item(item))
	button.pressed.connect(action)
	row.add_child(button)
	_list.add_child(row)

func _show(slot: int, id: String) -> void:
	var problem := Housing.show_item(_city, _piece, slot, id)
	if not problem.is_empty():
		EventBus.toast_requested.emit(problem)
	_refresh()

func _inventory() -> Inventory:
	return get_tree().get_first_node_in_group("player").get_node("Inventory") as Inventory

func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or (event.is_action_pressed("interact") and not UIFocus.is_joypad(event))):
		close()
		get_viewport().set_input_as_handled()
