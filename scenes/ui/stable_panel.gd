extends CanvasLayer
## Painel do haras: compra e escolha da montaria. Abre com
## `EventBus.stable_requested`. À esquerda ficam as montarias do jogador
## (as mesmas em qualquer haras) e as que este haras vende; à direita, o
## personagem montado na que estiver em foco.

const PREVIEW_SCALE := 3.0
const PREVIEW_SPEED := 175.0
## Troca de direção da prévia, em segundos.
const TURN_TIME := 2.6
const TURNS := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]

var _stable := ""
var _shown := ""
var _time := 0.0
var _root := PanelContainer.new()
var _title := Label.new()
var _gold := Label.new()
var _list := VBoxContainer.new()
var _name := Label.new()
var _speed := Label.new()
var _desc := Label.new()
var _stage := Control.new()
var _anchor := Node2D.new()
var _doll := CharacterVisual.new()

func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("stable_panel")
	hide()
	_build()
	set_process(false)
	EventBus.stable_requested.connect(open)

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_root.offset_left = -480
	_root.offset_right = 480
	_root.offset_top = -300
	_root.offset_bottom = 300
	add_child(_root)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_root.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	_title.theme_type_variation = &"TitleLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	top.add_child(_gold)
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
	cols.add_child(_build_preview())
	var row := HBoxContainer.new()
	box.add_child(row)
	var hint := Label.new()
	hint.theme_type_variation = &"MutedLabel"
	InputHints.bind(hint, func() -> void: hint.text = Lang.t("Chamar ou dispensar a montaria: %s") % InputHints.hint("mount"))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(hint)
	var close_button := Button.new()
	InputHints.bind(close_button, func() -> void: close_button.text = InputHints.adapt(Lang.t("Fechar (Esc)")))
	close_button.pressed.connect(close)
	row.add_child(close_button)

func _build_preview() -> Control:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	frame.custom_minimum_size = Vector2(330, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	frame.add_child(box)
	_stage.custom_minimum_size = Vector2(300, 270)
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_stage)
	_anchor.scale = Vector2(PREVIEW_SCALE, PREVIEW_SCALE)
	_anchor.position = Vector2(152, 200)
	_stage.add_child(_anchor)
	_doll.auto_motion = false
	_anchor.add_child(_doll)
	_name.theme_type_variation = &"HeaderLabel"
	box.add_child(_name)
	box.add_child(_speed)
	_desc.theme_type_variation = &"MutedLabel"
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_desc)
	return frame

func open(stable_id: String) -> void:
	if visible or UIPause.is_blocked(self):
		return
	_stable = stable_id
	var data := DialogueDB.get_dialogue("stable_" + stable_id)
	_title.text = String(data.get("stable_name", Lang.t("Haras")))
	show()
	UIPause.acquire(self)
	_dress()
	_refresh()
	_preview(Mounts.active if not Mounts.active.is_empty() else (_for_sale()[0] if not _for_sale().is_empty() else ""))
	set_process(true)
	UIFocus.focus_first(_list)

func close() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	_doll.unmount()
	_shown = ""
	get_viewport().gui_release_focus()
	UIPause.release(self)

## Bioma do haras: decide o que ele vende.
func biome() -> String:
	return Mounts.stable_biome(_stable)

func _for_sale() -> Array[String]:
	return Mounts.stock(biome()).filter(func(id: String) -> bool: return not Mounts.owns(id))

func _dress() -> void:
	_doll.set_appearance(GameState.appearance)
	_doll.set_class(GameState.player_class if not GameState.player_class.is_empty() else "knight")
	_doll.set_equipment(_player().get_node("Equipment").slots)

func _refresh() -> void:
	var memo := UIFocus.remember(_root)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_gold.text = Lang.t("Ouro: %d") % _inventory().gold
	_header(Lang.t("Suas montarias"))
	if Mounts.owned.is_empty():
		_note(Lang.t("Você ainda não tem nenhuma."))
	for id in Mounts.owned:
		var on := id == Mounts.active
		_row(id, Lang.t("Equipada") if on else Lang.t("Equipar"), on, _equip.bind(id))
	_header(Lang.t("À venda aqui"))
	var sale := _for_sale()
	if sale.is_empty():
		_note(Lang.t("Você já tem todas as deste haras."))
	for id in sale:
		_row(id, Lang.t("%d de ouro") % Mounts.price(id), _inventory().gold < Mounts.price(id), _buy.bind(id))
	UIFocus.restore(_root, memo)

func _header(text: String) -> void:
	var label := Label.new()
	label.theme_type_variation = &"HeaderLabel"
	label.text = text
	_list.add_child(label)

func _note(text: String) -> void:
	var label := Label.new()
	label.theme_type_variation = &"MutedLabel"
	label.text = text
	_list.add_child(label)

func _row(id: String, text: String, off: bool, action: Callable) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_" + id
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.mouse_entered.connect(_preview.bind(id))
	var icon := TextureRect.new()
	icon.texture = Mounts.icon(id)
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", -4)
	texts.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(texts)
	var title := Label.new()
	title.text = Mounts.mount_name(id)
	texts.add_child(title)
	var note := Label.new()
	note.theme_type_variation = &"MutedLabel"
	note.text = "%s · %s" % [Mounts.species(id).name, Mounts.speed_text(id)]
	texts.add_child(note)
	# Sem `disabled`: o controle precisa focar a linha para ver a prévia.
	var button := Button.new()
	button.name = "Action"
	button.text = text
	button.custom_minimum_size = Vector2(150, 0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if off:
		button.modulate = Color(0.68, 0.66, 0.62)
	UIFocus.set_key(button, "mount:" + id)
	button.focus_entered.connect(_preview.bind(id))
	button.mouse_entered.connect(_preview.bind(id))
	button.pressed.connect(action)
	row.add_child(button)
	_list.add_child(row)

func _equip(id: String) -> void:
	if Mounts.equip(id):
		GameAudio.play_fx("equip")
	_refresh()

func _buy(id: String) -> void:
	if not Mounts.buy(id, _inventory()):
		EventBus.toast_requested.emit(Lang.t("Faltam %d de ouro.") % (Mounts.price(id) - _inventory().gold))
		return
	Mounts.equip(id)
	GameAudio.play_fx("coin")
	EventBus.toast_requested.emit(Lang.t("%s é sua montaria. Chame com %s.") % [Mounts.mount_name(id), InputHints.hint("mount")])
	_refresh()
	_preview(id)

func _preview(id: String) -> void:
	if id == _shown or id.is_empty():
		return
	_shown = id
	_doll.mount(id)
	_name.text = Mounts.mount_name(id)
	_speed.text = Mounts.speed_text(id)
	_desc.text = String(Mounts.info(id).get("desc", ""))

func _process(delta: float) -> void:
	_time += delta
	if _doll._ride:
		var way: Vector2 = TURNS[int(_time / TURN_TIME) % TURNS.size()]
		_doll._ride.advance(delta, MountSprite.row_for(way), way * PREVIEW_SPEED)

func _player() -> Node:
	return get_tree().get_first_node_in_group("player")

func _inventory() -> Inventory:
	return _player().get_node("Inventory") as Inventory

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
