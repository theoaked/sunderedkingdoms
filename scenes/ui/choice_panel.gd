extends CanvasLayer
## Escolha entre poucas opções, com o jogo parado: a aposta do altar e a peça
## do baú do chefe. `open(tree, título, texto, opções)`; cada opção é
## {title, text, call, icon?, details?}. Fechar sem escolher não faz nada.

const WIDTH := 560.0

var options: Array = []
var _title := ""
var _text := ""
var _buttons: Array[Button] = []

static func open(tree: SceneTree, title: String, text: String, p_options: Array) -> CanvasLayer:
	if current(tree) != null:
		return null
	var p: CanvasLayer = (load("res://scenes/ui/choice_panel.gd") as GDScript).new()
	p._title = title
	p._text = text
	p.options = p_options
	p.name = "ChoicePanel"
	tree.get_first_node_in_group("player").get_parent().add_child(p)
	return p

static func current(tree: SceneTree) -> CanvasLayer:
	return tree.get_first_node_in_group("choice_panel") as CanvasLayer

func _ready() -> void:
	add_to_group("choice_panel")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 14
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = WIDTH
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_line(box, _title, &"TitleLabel").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line(box, _text, &"MutedLabel")
	for i in options.size():
		var o: Dictionary = options[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(WIDTH - 30, 0)
		b.pressed.connect(choose.bind(i))
		box.add_child(b)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 12)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		b.add_child(row)
		if o.get("icon") is Texture2D:
			var pic := TextureRect.new()
			pic.texture = o.icon
			pic.custom_minimum_size = Vector2(48, 48)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(pic)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(words)
		var head := _line(words, String(o.title), &"")
		head.add_theme_color_override("font_color", o.get("color", Color("fff0cb")))
		_line(words, String(o.get("text", "")), &"").add_theme_color_override("font_color", Color("d8bd8c"))
		row.minimum_size_changed.connect(func() -> void: b.custom_minimum_size.y = row.get_combined_minimum_size().y + 20.0)
		b.custom_minimum_size.y = row.get_combined_minimum_size().y + 20.0
		_buttons.append(b)
	var later := Button.new()
	InputHints.bind(later, func() -> void: later.text = InputHints.adapt(Lang.t("Decidir depois (Esc / B)")))
	later.pressed.connect(close)
	box.add_child(later)
	UIPause.acquire(self)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Quem estava batendo não escolhe sem querer.
	for b in _buttons:
		b.disabled = true
	await get_tree().create_timer(0.35, true).timeout
	for b in _buttons:
		b.disabled = false
	_buttons[0].grab_focus()

func _line(parent: Control, text: String, style: StringName) -> Label:
	var l := Label.new()
	l.text = text
	if style != &"":
		l.theme_type_variation = style
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func is_open() -> bool:
	return visible

func choose(i: int) -> void:
	var what: Callable = options[i].call
	close()
	what.call()

func close() -> void:
	if not visible:
		return
	hide()
	remove_from_group("choice_panel")
	UIPause.release(self)
	queue_free()

func _exit_tree() -> void:
	if visible:
		hide()
		UIPause.release(self)

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
