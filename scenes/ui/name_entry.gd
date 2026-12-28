class_name NameEntry
extends LineEdit
## Campo do nome do personagem. Com teclado, é só digitar; o botão A do
## controle abre um quadro de letras por cima da tela.

const ROWS := ["ABCDEFGHIJ", "KLMNOPQRST", "UVWXYZÇÁÃÂ", "ÉÊÍÓÕÔÚ'-.", "0123456789"]
const KEY_SIZE := Vector2(46, 40)

var _pad: CanvasLayer
var _shown: Label
var _keys: Array[Button] = []
## O quadro escreve maiúscula no começo de cada palavra; `_caps` inverte.
var _caps := false

func _init() -> void:
	max_length = GameState.NAME_MAX
	placeholder_text = GameState.default_name()
	context_menu_enabled = false
	select_all_on_focus = true
	text_changed.connect(_on_typed)

func value() -> String:
	return GameState.clean_name(text)

func _on_typed(typed: String) -> void:
	var allowed := GameState.allowed_text(typed)
	if allowed != typed:
		var at := caret_column - (typed.length() - allowed.length())
		text = allowed
		caret_column = maxi(at, 0)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		accept_event()
		open_pad()

func _unhandled_input(event: InputEvent) -> void:
	if _pad == null:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_pad()
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X:
		get_viewport().set_input_as_handled()
		_erase()

func is_pad_open() -> bool:
	return _pad != null

func open_pad() -> void:
	if _pad:
		return
	_caps = false
	_pad = CanvasLayer.new()
	_pad.layer = 95
	_pad.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pad)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.7)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_shown = Label.new()
	_shown.theme_type_variation = &"TitleLabel"
	_shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shown.custom_minimum_size.y = 40
	box.add_child(_shown)
	var grid := GridContainer.new()
	grid.columns = ROWS[0].length()
	box.add_child(grid)
	_keys.clear()
	for row: String in ROWS:
		for letter in row:
			var key := _button(letter, _type.bind(letter), grid)
			key.custom_minimum_size = KEY_SIZE
			key.set_meta("letter", letter)
			_keys.append(key)
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(tools)
	_button("Aa", _toggle_caps, tools)
	_button(Lang.t("Espaço"), _type.bind(" "), tools)
	_button(Lang.t("Apagar (X)"), _erase, tools)
	_button(Lang.t("Pronto (B)"), close_pad, tools)
	_refresh()
	UIFocus.grab_deferred(_keys[0])

func close_pad() -> void:
	if _pad == null:
		return
	_pad.queue_free()
	_pad = null
	UIFocus.grab_deferred(self)

func _button(caption: String, action: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = caption
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _upper() -> bool:
	return (text.is_empty() or text.ends_with(" ")) != _caps

func _type(letter: String) -> void:
	if text.length() < max_length:
		text += letter if _upper() else letter.to_lower()
	_refresh()

func _erase() -> void:
	text = text.left(-1)
	_refresh()

func _toggle_caps() -> void:
	_caps = not _caps
	_refresh()

func _refresh() -> void:
	_shown.text = text if not text.is_empty() else "…"
	for key in _keys:
		var letter := String(key.get_meta("letter"))
		key.text = letter if _upper() else letter.to_lower()
