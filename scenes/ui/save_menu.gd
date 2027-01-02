extends CanvasLayer
## Partidas e opções. No menu inicial (`startup`) desenha a própria tela;
## dentro do jogo é a aba "Sistema" do CharacterMenu (ver `get_tab_content`).

const TITLE_FONT := preload("res://assets/ui/fonts/Jacquard24-Regular.ttf")
const BODY_FONT := preload("res://assets/ui/fonts/Jersey10-Regular.ttf")
const GOLD := Color("ffda87")
const IVORY := Color("fff0cb")
const MUTED := Color("b9c6c9")
## Na aba, o texto fica sobre pergaminho: cada cor clara tem a sua do tema.
const TAB_STYLE := {GOLD: &"HeaderLabel", IVORY: &"Label", MUTED: &"MutedLabel"}
const TAB_ID := "system"
const TITLE_SCENE := "res://scenes/ui/start_menu.tscn"

@export var startup := false
var _panel := VBoxContainer.new()
var _back: Callable
var _busy := false
var _center := CenterContainer.new()
var _tabs: CharacterMenu
## Página Vídeo: o que está escolhido e ainda não foi aplicado.
var _picked := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel.add_theme_constant_override("separation", 12)
	_center.add_child(_panel)
	if not startup:
		# O conteúdo fica na aba; este nó só guarda a lógica.
		hide()
		add_to_group("character_menu_tab")
		return
	layer = 90
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("07101dca")
	add_child(shade)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var valley := TextureRect.new()
	valley.texture = load("res://assets/ui/textures/title_valley.png")
	valley.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	valley.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	valley.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(valley)
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_center)
	_title()

# --- Aba do CharacterMenu ----------------------------------------------------

func get_tab_content() -> Control:
	return _center

func attach_menu(menu: CharacterMenu) -> void:
	_tabs = menu

func can_show_tab() -> bool:
	return not WorldManager.is_changing()

func on_tab_shown() -> void:
	if not _busy:
		_pause_page()

## Esc/B volta uma página; na primeira, o menu fecha.
func tab_cancel(_event: InputEvent) -> bool:
	if _busy:
		return true
	if not _back.is_valid():
		return false
	GameAudio.ui("back")
	_back.call()
	return true

## A aba está na tela? Abre se der (false: outro painel segura a pausa).
func _show_tab() -> bool:
	return _tabs != null and (_tabs.is_tab_open(TAB_ID) or _tabs.open_tab(TAB_ID))

func _unhandled_input(event: InputEvent) -> void:
	if startup and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not _busy and _back.is_valid():
			GameAudio.ui("back")
			_back.call()

func _page(back: Callable) -> void:
	_back = back
	for child in _panel.get_children():
		_panel.remove_child(child)
		child.queue_free()
	_panel.add_theme_constant_override("separation", 12)
	_width(330)

func _width(value: float) -> void:
	_panel.custom_minimum_size.x = value
	if startup:
		# No título, o menu fica à esquerda da paisagem.
		_center.anchor_right = maxf(0.42, (value + 32.0) / 1280.0)

func _label(value: String, size: int, color: Color, title := false, parent: Control = null) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent else _panel).add_child(label)
	label.add_theme_font_override("font", TITLE_FONT if title else BODY_FONT)
	label.add_theme_font_size_override("font_size", size)
	if not startup and not title and not parent is Button:
		label.theme_type_variation = TAB_STYLE[color]
		return label
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color("060c16"))
	label.add_theme_constant_override("shadow_offset_y", 4 if title else 2)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("outline_size", 4 if title else 2)
	label.add_theme_color_override("font_outline_color", Color("06101e"))
	return label

func _ornament() -> void:
	var rule := Control.new()
	rule.custom_minimum_size.y = 18
	_panel.add_child(rule)
	rule.draw.connect(func():
		var mid := Vector2(floorf(rule.size.x / 2), 9)
		for side in [-1, 1]:
			rule.draw_line(mid + Vector2(19 * side, 0), mid + Vector2(140 * side, 0), Color("ab8152"), 1)
			rule.draw_rect(Rect2(mid + Vector2(13 * side - 1, -1), Vector2(3, 3)), GOLD)
		var diamond := PackedVector2Array([mid + Vector2(0,-8), mid + Vector2(7,0), mid + Vector2(0,8), mid + Vector2(-7,0)])
		rule.draw_colored_polygon(diamond, GOLD)
		rule.draw_rect(Rect2(mid - Vector2(2,2), Vector2(4,4)), Color("973a25"))
	)

func _heading(value: String) -> void:
	_label(value, 60 if startup else 46, GOLD, true)
	_ornament()

func _button(caption: String, action: Callable, disabled := false, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = caption
	b.disabled = disabled
	b.pressed.connect(action)
	(parent if parent else _panel).add_child(b)
	b.custom_minimum_size.y = 54 if startup else 46
	b.add_theme_font_override("font", BODY_FONT)
	b.add_theme_font_size_override("font_size", 32 if startup else 28)
	if not startup:
		return b
	b.add_theme_color_override("font_color", IVORY)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("091727ed") if state == "normal" else Color("23374b")
		if state == "disabled":
			style.bg_color = Color("071220ed")
		var highlight: bool = state in ["hover", "pressed", "focus"]
		style.border_color = GOLD if highlight else Color("796348")
		style.set_border_width_all(2 if highlight else 1)
		style.set_corner_radius_all(3)
		style.draw_center = state != "focus"
		b.add_theme_stylebox_override(state, style)
	return b

func _title() -> void:
	get_tree().root.title = Lang.game_title()
	GameAudio.set_ambience("forest")
	_page(Callable())
	var logo := _label(Lang.t("Reinos\nPartidos"), 108, GOLD, true)
	logo.add_theme_constant_override("line_spacing", -33)
	_ornament()
	var new_game := _button(Lang.t("Novo jogo"), _launch.bind(0))
	var load_game := _button(Lang.t("Carregar"), open_slots.bind(false))
	_button(Lang.t("Vídeo"), _video_options)
	_button(Lang.t("Áudio"), _audio_options)
	_button(Lang.t("Idioma: Português"), _switch_language).name = "Language"
	_button(Lang.t("Sair"), GameAudio.quit_game)
	var found := _any_save()
	load_game.disabled = not found
	UIFocus.grab_deferred(load_game if found else new_game)

func _any_save() -> bool:
	return range(1, SaveSystem.SLOT_COUNT + 1).any(func(slot: int) -> bool: return not SaveSystem.saves_of(slot).is_empty())

## Só aqui, com o jogo fechado: nada na tela guarda texto do outro idioma.
func _switch_language() -> void:
	GameOptions.language = "en" if Lang.code() == Lang.DEFAULT else Lang.DEFAULT
	Lang.use(GameOptions.language)
	_title()
	if not GameOptions.save_preferences():
		_label(Lang.t("Não foi possível gravar as preferências em disco."), 22, GOLD)
	UIFocus.grab_deferred(_panel.get_node("Language"))

func open_pause() -> void:
	if _tabs != null:
		_tabs.open_tab(TAB_ID)

func _pause_page() -> void:
	_page(Callable())
	_heading(Lang.t("Jogo pausado"))
	UIFocus.grab_deferred(_button(Lang.t("Continuar"), _resume))
	var files := _pair()
	_button(Lang.t("Salvar"), save_now, false, files)
	_button(Lang.t("Carregar"), open_slots.bind(false), not _any_save(), files)
	_button(Lang.t("Opções"), _options)
	_button(Lang.t("Menu inicial"), _confirm.bind(Lang.t("Voltar ao início?"), Lang.t("O progresso não salvo será perdido."), Lang.t("Voltar ao início"), _return_to_title, _pause_page))

## Linha com dois botões do mesmo tamanho.
func _pair() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.child_entered_tree.connect(func(b: Node) -> void: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL)
	_panel.add_child(row)
	return row

func _rename() -> void:
	_page(_resources)
	_panel.custom_minimum_size.x = 420
	_heading(Lang.t("Nome"))
	var field := NameEntry.new()
	field.name = "NameField"
	field.text = GameState.player_name
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.custom_minimum_size.y = 54
	field.add_theme_font_override("font", BODY_FONT)
	field.add_theme_font_size_override("font_size", 32)
	_panel.add_child(field)
	var accept := func(_typed := "") -> void:
		GameState.set_player_name(field.value())
		_resources()
	field.text_submitted.connect(accept)
	_button(Lang.t("Confirmar"), accept)
	_button(Lang.t("Cancelar"), _resources)
	UIFocus.grab_deferred(field)

func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_panel.add_child(row)
	var label := _label(title, 28, IVORY, false, row)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row

func _option_button(row: HBoxContainer, text: String, action: Callable, width: int) -> Button:
	var b := _button(text, action, false, row)
	b.custom_minimum_size = Vector2(width, 46 if startup else 38)
	b.add_theme_font_size_override("font_size", 26)
	return b

func _options() -> void:
	_page(_pause_page)
	_panel.custom_minimum_size.x = 544
	_panel.add_theme_constant_override("separation", 7)
	_heading(Lang.t("Opções"))
	var cross := _option_button(_row(Lang.t("Mostrar mira")), "", _toggle_crosshair, 210)
	cross.name = "Crosshair"
	UIFocus.grab_deferred(cross)
	_option_button(_row(Lang.t("Tremor e pausa nos golpes")), "", _toggle_impact, 210).name = "Impact"
	_stepper(Lang.t("Campo de visão"), "view", _change_view)
	_label(Lang.t("Quanto do mapa cabe na tela. O normal é 100%."), 22, MUTED).name = "Status"
	var walk := _option_button(_row(Lang.t("Andar com o mouse")), "", _toggle_click_move, 210)
	walk.name = "ClickMove"
	_label(Lang.t("Só mouse e teclado: esquerdo anda e persegue, direito ataca parado."), 22, MUTED)
	_button(Lang.t("Vídeo"), _video_options)
	_button(Lang.t("Áudio"), _audio_options)
	if DebugMode.enabled():
		_button(Lang.t("Recursos de teste"), _resources)
	_button(Lang.t("Voltar"), _pause_page)
	_update_options()

## Linha com − valor +: os nós se chamam less_<id>, <id> e more_<id>.
func _stepper(title: String, id: String, action: Callable) -> void:
	var row := _row(title)
	var pair: Array[Button] = []
	for step in [-1, 1]:
		var b := _option_button(row, "−" if step < 0 else "+", action.bind(step), 50)
		pair.append(b)
		b.name = ("less_" if step < 0 else "more_") + id
		_repeat_while_held(b, action.bind(step))
		if step < 0:
			var value := _label("", 32, GOLD, false, row)
			value.name = id
			value.custom_minimum_size.x = 94
	# O valor no meio afasta os dois, e o direcional pulava para outra linha.
	pair[0].focus_neighbor_right = pair[0].get_path_to(pair[1])
	pair[1].focus_neighbor_left = pair[1].get_path_to(pair[0])

## Nada muda na janela até Aplicar: percorrer as opções não pisca a tela.
func _video_options() -> void:
	var back := _title if startup else _options
	var screen := GameOptions.screen
	_picked = {"mode": screen.mode, "shape": screen.shape, "resolution": screen.resolution}
	_page(back)
	_width(600)
	_heading(Lang.t("Vídeo"))
	_choice(Lang.t("Modo de tela"), "mode")
	_choice(Lang.t("Proporção"), "shape")
	_choice(Lang.t("Resolução"), "resolution")
	_label("", 22, MUTED).name = "VideoStatus"
	_button(Lang.t("Aplicar"), _apply_video).name = "Apply"
	_button(Lang.t("Voltar"), back)
	_update_video()
	UIFocus.grab_deferred(_panel.find_child("more_mode", true, false))

## Linha com ‹ valor ›, que dá a volta nas pontas.
func _choice(title: String, id: String) -> void:
	var row := _row(title)
	_option_button(row, "‹", _pick_video.bind(id, -1), 50).name = "less_" + id
	var value := _label("", 28, GOLD, false, row)
	value.name = id
	value.custom_minimum_size.x = 240
	_option_button(row, "›", _pick_video.bind(id, 1), 50).name = "more_" + id

func _pick_video(id: String, step: int) -> void:
	var screen := GameOptions.screen
	var options: Array = {"mode": screen.MODES, "shape": screen.SHAPES.keys(),
		"resolution": screen.sizes(_picked.mode, _picked.shape)}[id]
	_picked[id] = options[posmod(options.find(_picked[id]) + step, options.size())]
	_picked.resolution = screen.closest(_picked.resolution, _picked.mode, _picked.shape)
	_update_video()

func _update_video() -> void:
	var screen := GameOptions.screen
	_set_text("mode", {"fullscreen": Lang.t("Tela cheia"), "borderless": Lang.t("Janela sem bordas"), "window": Lang.t("Janela")}[_picked.mode])
	_set_text("shape", Lang.t("Automática") if _picked.shape == "auto" else _picked.shape)
	var size: Vector2i = _picked.resolution
	_set_text("resolution", Lang.t("Automática") if size == screen.AUTO else "%d × %d" % [size.x, size.y])
	_set_text("VideoStatus", Lang.t("Automática desenha no tamanho da tela: é a mais nítida."))
	var same: bool = _picked.mode == screen.mode and _picked.shape == screen.shape and size == screen.resolution
	(_panel.get_node("Apply") as Button).disabled = same

func _apply_video() -> void:
	GameOptions.screen.use(_picked.mode, _picked.shape, _picked.resolution)
	var saved := GameOptions.save_preferences()
	_update_video()
	UIFocus.grab_deferred(_panel.find_child("more_mode", true, false))
	if not saved:
		_set_text("VideoStatus", Lang.t("Não foi possível gravar as preferências em disco."))

func _audio_options() -> void:
	var back := _title if startup else _options
	_page(back)
	_panel.custom_minimum_size.x = 445
	_heading(Lang.t("Áudio"))
	var names := {"master": Lang.t("Geral"), "music": Lang.t("Música"), "effects": Lang.t("Efeitos"), "interface": "Menus", "ambience": Lang.t("Ambiente")}
	for key in names:
		var row := _row(names[key])
		var less := _option_button(row, "−", _change_volume.bind(key, -5), 50)
		less.name = "Less_" + key
		if key == "master":
			UIFocus.grab_deferred(less)
		var value := _label("%d%%" % GameOptions.volumes[key], 30, GOLD, false, row)
		value.custom_minimum_size.x = 82
		value.name = "Value_" + key
		_option_button(row, "+", _change_volume.bind(key, 5), 50).name = "More_" + key
	_label("", 22, MUTED).name = "AudioStatus"
	_button(Lang.t("Voltar"), back)

func _change_volume(key: String, step: int) -> void:
	GameOptions.volumes[key] = clampi(GameOptions.volumes[key] + step, 0, 100)
	_panel.find_child("Value_" + key, true, false).text = "%d%%" % GameOptions.volumes[key]
	var saved := GameOptions.save_preferences()
	_panel.get_node("AudioStatus").text = "" if saved else Lang.t("Não foi possível salvar as preferências.")
	if key == "effects":
		GameAudio.play_fx("swing", -4)

func _update_options() -> void:
	_set_text("Crosshair", Lang.t("Sim") if GameOptions.show_crosshair else Lang.t("Não"))
	_set_text("Impact", Lang.t("Sim") if GameOptions.impact else Lang.t("Não"))
	_set_text("ClickMove", Lang.t("Sim") if GameOptions.click_move else Lang.t("Não"))
	_set_text("view", "%d%%" % GameOptions.view)
	_set_text("xp", GameOptions.rate_label())
	_set_text("Example", Lang.t("A cada 100 XP de combate e missões, você recebe %d XP.") % roundi(100 * GameOptions.xp_multiplier))
	_show_toggle("Godmode", DebugMode.godmode)
	_show_toggle("RevealMap", DebugMode.reveal_map)

## As opções se dividem entre páginas: só muda o que está na tela.
func _set_text(id: String, value: String) -> void:
	var node := _panel.find_child(id, true, false)
	if node:
		node.text = value

func _show_toggle(id: String, active: bool) -> void:
	var button := _panel.find_child(id, true, false) as Button
	if button:
		button.text = Lang.t("Ligado") if active else Lang.t("Desligado")
		button.modulate = Color("98ffbc") if active else Color.WHITE

func _toggle_map() -> void:
	DebugMode.reveal_map = not DebugMode.reveal_map
	_update_options()

func _toggle_crosshair() -> void:
	GameOptions.show_crosshair = not GameOptions.show_crosshair
	_save_options()

func _toggle_impact() -> void:
	GameOptions.impact = not GameOptions.impact
	_save_options()

func _toggle_click_move() -> void:
	GameOptions.click_move = not GameOptions.click_move
	_save_options()

func _change_view(step: int) -> void:
	GameOptions.change_view(step)
	_save_options()

func _change_xp(step: int) -> void:
	GameOptions.change_xp(step)
	_save_options()

## Segurar o botão repete a ação: são 200 passos de 5% até o limite.
func _repeat_while_held(button: Button, action: Callable) -> void:
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	var timer := Timer.new()
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.one_shot = true
	button.add_child(timer)
	button.button_down.connect(timer.start.bind(0.4))
	button.button_up.connect(timer.stop)
	timer.timeout.connect(func() -> void:
		action.call()
		timer.start(0.05))

func _save_options() -> void:
	_update_options()
	if not GameOptions.save_preferences():
		var problem := Lang.t("Não foi possível gravar as preferências em disco.")
		_set_text("Status", problem)
		_set_text("Example", problem)

func _toggle_godmode() -> void:
	DebugMode.toggle_godmode()
	_update_options()

func _resources() -> void:
	_page(_options)
	_panel.custom_minimum_size.x = 680
	_panel.add_theme_constant_override("separation", 7)
	_heading(Lang.t("Recursos de teste"))
	_stepper(Lang.t("Multiplicador de XP"), "xp", _change_xp)
	_label("", 22, MUTED).name = "Example"
	var god := _option_button(_row("Godmode  (F12)"), "", _toggle_godmode, 210)
	god.name = "Godmode"
	god.tooltip_text = Lang.t("Imortalidade, mana e vigor infinitos e abate em um golpe.")
	var map := _option_button(_row(Lang.t("Revelar todo o mapa")), "", _toggle_map, 210)
	map.name = "RevealMap"
	map.tooltip_text = Lang.t("Mostra áreas ocultas sem alterar a exploração ou liberar viagens.")
	for category in ["Ouro", "Skills", "Talentos", "Níveis"]:
		var row := _row(Lang.t(category))
		row.get_child(0).name = category
		var amounts := [1, 5, 10, 50]
		if category == "Ouro":
			amounts = [100, 1000, 10000, 100000]
		elif category == "Níveis":
			amounts = [1, 5, 10, 25]
		for amount in amounts:
			var b := _option_button(row, "+%d" % amount, _grant.bind(category, amount), 104)
			b.name = category + str(amount)
	var extras := _pair()
	_button(Lang.t("Itens lendários"), _grant.bind("Lendários", 0), false, extras)
	_button(Lang.t("Mudar o nome"), _rename, false, extras)
	_label("", 24, GOLD).name = "Result"
	extras = _pair()
	_button(Lang.t("Ferramentas"), _grant.bind("Ferramentas", 0), false, extras).name = "Tools"
	_button(Lang.t("Voltar"), _options, false, extras)
	_update_options()
	_update_totals()
	UIFocus.focus_first(_panel)

func _update_totals() -> void:
	var player := get_tree().get_first_node_in_group("player")
	_panel.find_child("Ouro", true, false).text = Lang.t("Ouro   %d") % player.inventory.gold
	_panel.find_child("Skills", true, false).text = Lang.t("Skills livres   %d") % player.stats.skill_points
	_panel.find_child("Talentos", true, false).text = Lang.t("Talentos livres   %d") % PerkSystem.points
	_panel.find_child("Níveis", true, false).text = Lang.t("Nível   %d") % player.stats.level

func _grant(category: String, amount: int) -> void:
	var main := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player")
	match category:
		"Ouro": main.debug_grant(player, amount, 0)
		"Skills": main.debug_grant(player, 0, 0, amount)
		"Talentos": main.debug_grant(player, 0, amount)
		"Níveis": main.debug_add_levels(player, amount)
		"Lendários": amount = main.debug_grant_legendaries(player)
		"Ferramentas":
			var tools := preload("res://scripts/world/tools.gd")
			amount = tools.IDS.size() - tools.owned().size()
			for id in tools.IDS:
				tools.give(id)
	_panel.get_node("Result").text = "%s  +%d" % [Lang.t(category), amount]
	_update_totals()

func _resume() -> void:
	_tabs.close()

func _return_to_title() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE)

## Um personagem por linha. `saving` só aparece com a lista cheia e um
## personagem novo: é preciso escolher quem sai.
func open_slots(saving: bool) -> void:
	if not startup and not _show_tab():
		return
	_page(_title if startup else _pause_page)
	_width(680)
	_heading(Lang.t("Salvar jogo") if saving else Lang.t("Carregar jogo"))
	if saving:
		_label(Lang.t("A lista está cheia. Escolha quem dá lugar ao personagem novo."), 23, MUTED)
	var rows := _scroll()
	var focus: Button
	for slot in range(1, SaveSystem.SLOT_COUNT + 1):
		if SaveSystem.saves_of(slot).is_empty():
			continue
		var newest := {}
		for entry in _entries(slot):
			if not entry.data.is_empty() and (newest.is_empty() or entry.stamp > newest.stamp):
				newest = entry
		var valid := not newest.is_empty()
		var row := _save_row(rows, "Slot%d" % slot, _select.bind(slot, saving), not saving and not valid,
			_ask_erase.bind(slot, -1))
		row.get_child(1).visible = not saving
		var b: Button = row.get_child(0)
		var number := _label("%02d" % slot, 42, GOLD if valid else MUTED, true, b)
		number.position = Vector2(4, 13)
		number.size = Vector2(70, 52)
		var summary := Lang.t("Arquivo inválido")
		if valid:
			summary = _hero(newest.data)
			if not startup and slot == SaveSystem.active_slot:
				summary += Lang.t("  ·  Atual")
		_slot_text(b, summary, 27, 8, IVORY if valid else MUTED)
		_slot_text(b, _place(newest.data) + "   /   " + _day(newest.stamp) if valid else "", 21, 44, MUTED)
		if not b.disabled and (not focus or (not startup and slot == SaveSystem.active_slot)):
			focus = b
	_fit_scroll(rows)
	if rows.get_child_count() == 0:
		_label(Lang.t("Nenhuma partida salva."), 26, MUTED)
	var back := _button(Lang.t("Voltar"), _back)
	UIFocus.grab_deferred(focus if focus else back)

## Os saves de um personagem: o manual e os automáticos.
func _open_character(slot: int) -> void:
	_page(open_slots.bind(false))
	_width(680)
	_heading(Lang.t("Carregar jogo"))
	var rows := _scroll()
	var focus: Button
	for entry in _entries(slot):
		var valid: bool = not entry.data.is_empty()
		var row := _save_row(rows, "auto%d" % entry.auto, _pick.bind(slot, entry.auto), not valid,
			_ask_erase.bind(slot, entry.auto))
		var b: Button = row.get_child(0)
		var kind := Lang.t("Save automático") if entry.auto > 0 else Lang.t("Save manual")
		_slot_text(b, kind + "   /   " + _day(entry.stamp), 27, 8, IVORY if valid else MUTED, 20)
		_slot_text(b, "%s   /   %s" % [_hero(entry.data), _place(entry.data)] if valid else Lang.t("Arquivo inválido"), 21, 44, MUTED, 20)
		if valid and not focus:
			focus = b
	_fit_scroll(rows)
	var back := _button(Lang.t("Voltar"), _back)
	UIFocus.grab_deferred(focus if focus else back)

## [{auto, data, stamp}], o manual primeiro. `data` vazio = arquivo inválido.
func _entries(slot: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for auto in SaveSystem.saves_of(slot):
		var data := SaveSystem.read_slot(slot, auto)
		out.append({"auto": auto, "data": data, "stamp": _stamp(data, slot, auto)})
	return out

func _scroll() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	return rows

func _fit_scroll(rows: VBoxContainer) -> void:
	rows.get_parent().custom_minimum_size.y = minf(rows.get_child_count() * 90.0, 450.0 if startup else 360.0)

func _save_row(rows: Control, id: String, action: Callable, disabled: bool, remove: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	rows.add_child(row)
	var b := _button("", action, disabled, row)
	b.name = id
	b.custom_minimum_size.y = 82
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var trash := _button(Lang.t("Apagar"), remove, false, row)
	trash.name = "Erase" + id
	trash.custom_minimum_size.x = 104
	trash.add_theme_font_size_override("font_size", 25)
	return row

func _hero(data: Dictionary) -> String:
	var hero := PlayerClassDB.archetype_name(String(data.get("class", "")))
	if hero.is_empty():
		hero = Lang.t("Aventureiro")
	var called := GameState.clean_name(String(data.get("name", "")))
	if not called.is_empty():
		hero = "%s  ·  %s" % [called, hero]
	return Lang.t("%s  ·  Nível %d") % [hero, int(data.player.stats.get("level", 1))]

func _place(data: Dictionary) -> String:
	var map := String(data.get("world", {}).get("map_id", ""))
	if FinaleMap.has(map):
		return String(FinaleMap.def(map).name)
	return Lang.t(String(data.get("map_name", map if not map.is_empty() else "Reinos Partidos")))

func _slot_text(b: Button, value: String, size: int, y: int, color: Color, x := 76) -> void:
	var line := _label(value, size, color, false, b)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.position = Vector2(x, y)
	line.size = Vector2(548 - x, 30)

func _stamp(data: Dictionary, slot: int, auto: int) -> String:
	var stamp := String(data.get("saved_at", ""))
	if stamp.length() < 16:
		var unix := FileAccess.get_modified_time(SaveSystem.slot_path(slot, auto))
		stamp = Time.get_datetime_string_from_unix_time(unix + int(Time.get_time_zone_from_system().bias) * 60, true)
	return stamp

func _day(stamp: String) -> String:
	return "%s/%s/%s  %s" % [stamp.substr(8,2), stamp.substr(5,2), stamp.left(4), stamp.substr(11,5)]

func _select(slot: int, saving: bool) -> void:
	var found := SaveSystem.saves_of(slot)
	if saving:
		_confirm(Lang.t("Sobrescrever?"), Lang.t("O personagem %02d e os saves automáticos dele serão apagados.") % slot,
			Lang.t("Salvar por cima"), _save.bind(slot), open_slots.bind(true))
	elif found.size() > 1:
		_open_character(slot)
	else:
		_pick(slot, found[0])

func _pick(slot: int, auto: int) -> void:
	if startup:
		_launch(slot, auto)
	else:
		_confirm(Lang.t("Carregar %02d?") % slot, Lang.t("O progresso não salvo será perdido."),
			Lang.t("Carregar partida"), _launch.bind(slot, auto),
			_open_character.bind(slot) if SaveSystem.saves_of(slot).size() > 1 else open_slots.bind(false))

## `auto` -1 = o personagem inteiro.
func _ask_erase(slot: int, auto: int) -> void:
	var cancel := open_slots.bind(false) if auto < 0 else _open_character.bind(slot)
	var what := Lang.t("O save manual e os automáticos do personagem %02d serão apagados.") % slot if auto < 0 \
		else Lang.t("O save automático será apagado.") if auto > 0 else Lang.t("O save manual será apagado.")
	_confirm(Lang.t("Apagar?"), what + "\n" + Lang.t("Não dá para desfazer."), Lang.t("Apagar"), _erase.bind(slot, auto), cancel)

func _erase(slot: int, auto: int) -> void:
	var ok := SaveSystem.erase_character(slot) if auto < 0 else SaveSystem.erase(slot, auto)
	if auto >= 0 and not SaveSystem.saves_of(slot).is_empty():
		_open_character(slot)
	elif _any_save():
		open_slots(false)
	elif startup:
		_title()
	else:
		_pause_page()
	if not ok:
		_label(Lang.t("Não foi possível apagar o save."), 22, GOLD)

func _confirm(title: String, warning: String, accept: String, action: Callable, cancel: Callable) -> void:
	_page(cancel)
	_heading(title)
	_label(warning, 24, IVORY)
	_button(accept, action)
	UIFocus.grab_deferred(_button(Lang.t("Cancelar"), cancel))

## F5 e "Salvar": grava no espaço do personagem, ou no primeiro livre.
func save_now() -> void:
	var slot := SaveSystem.active_slot if SaveSystem.active_slot > 0 else SaveSystem.free_slot()
	if slot > 0:
		_save(slot)
	else:
		open_slots(true)

func _save(slot: int) -> void:
	var open := _tabs != null and _tabs.is_tab_open(TAB_ID)
	if SaveSystem.save_game(slot):
		if open:
			_resume()
		EventBus.game_saved.emit()
	elif open:
		_pause_page()
		_label(Lang.t("Falha ao gravar. Verifique a pasta de saves."), 22, GOLD)
	else:
		EventBus.toast_requested.emit(Lang.t("Não foi possível salvar o jogo."))

func _launch(slot: int, auto := 0) -> void:
	if _busy:
		return
	var data := SaveSystem.read_slot(slot, auto) if slot > 0 else {}
	if slot > 0 and data.is_empty():
		open_slots(false)
		_label(Lang.t("Não foi possível ler a partida."), 22, GOLD)
		return
	_busy = true
	_page(Callable())
	_label(Lang.t("Carregando…"), 38, GOLD)
	await get_tree().process_frame
	await get_tree().process_frame
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.start_slot = slot
	game.initial_save = data
	get_tree().change_scene_to_node(game)
