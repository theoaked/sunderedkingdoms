extends HBoxContainer
## Reputação em cada corte e guilda. As missões e o estoque usam as mesmas
## regras dos intendentes, inclusive quando se abre uma partida antiga.

const TAB_ID := "ranks"
const GREEN := Color("296123")
const GOLD := Color("ffd75a")
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _details := VBoxContainer.new()
var _buttons := {}
var _selected := ""

func _init() -> void:
	name = "RanksTab"
	add_theme_constant_override("separation", 16)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 390
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_list)
	# Seis postos com peça e privilégio não cabem sempre na altura: a rolagem
	# acompanha o foco, e cada cartão recebe foco (teclado e controle).
	_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_details.size_flags_horizontal = SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", 6)
	_scroll.add_child(_details)

func get_tab_content() -> Control:
	return self

func on_tab_shown() -> void:
	if _buttons.is_empty():
		for guild in [false, true]:
			_label(_list, Lang.t("Guildas") if guild else Lang.t("Cidades"), &"TitleLabel")
			for id in Reputation.factions():
				if id.begins_with("market_guilda_") == guild:
					_add_faction(id)
	for id: String in _buttons:
		var button: Button = _buttons[id]
		button.text = Reputation.title(id).trim_prefix(Lang.t("Guilda · "))
		button.get_node("Rank").text = "%d / %d" % [Reputation.rank(id), Reputation.quest_ids(id).size()]
	if _selected.is_empty():
		_selected = _buttons.keys()[0]
	_show_faction(_selected)
	UIFocus.grab_deferred(_buttons[_selected])

func _add_faction(id: String) -> void:
	var button := Button.new()
	button.custom_minimum_size.y = 40
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.toggle_mode = true
	button.focus_entered.connect(_show_faction.bind(id))
	button.pressed.connect(_show_faction.bind(id))
	_list.add_child(button)
	var rank := _label(button, "", &"LightLabel")
	rank.name = "Rank"
	rank.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	rank.offset_right = -14
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rank.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rank.mouse_filter = MOUSE_FILTER_IGNORE
	_buttons[id] = button

func _show_faction(id: String) -> void:
	if id != _selected:
		_scroll.scroll_vertical = 0
	_selected = id
	for key in _buttons:
		var button: Button = _buttons[key]
		button.set_pressed_no_signal(key == id)
		button.get_node("Rank").modulate = GOLD if key == id else Color.WHITE
	for child in _details.get_children():
		_details.remove_child(child)
		child.queue_free()
	var level := Reputation.rank(id)
	var quests := Reputation.quest_ids(id)
	var guild := id.begins_with("market_guilda_")
	var header := HBoxContainer.new()
	_details.add_child(header)
	# Mesma sentinela da praça, parada e de frente.
	var city := id.trim_prefix("market_guilda_").trim_prefix("court_")
	var portrait := Control.new()
	portrait.custom_minimum_size = Vector2(88, 88)
	portrait.size_flags_vertical = SIZE_SHRINK_CENTER
	portrait.set_meta("appearance_id", "folk_%s_%s" % ["patrol" if guild else "watch", city])
	header.add_child(portrait)
	var visual := CharacterVisual.new()
	visual.position = Vector2(44, 58)
	visual.scale = Vector2(2, 2)
	visual.process_mode = Node.PROCESS_MODE_DISABLED
	portrait.add_child(visual)
	var title := VBoxContainer.new()
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	header.add_child(title)
	_label(title, Reputation.title(id), &"TitleLabel")
	_label(title, "Rank %d  ·  %s" % [level, Reputation.rank_name(id, level)], &"HeaderLabel")
	var giver := String(QuestDB.get_quest(quests[0]).get("return_to", ""))
	if _no_crown(id):
		giver = Lang.t("O trono está vazio. O Conde Bertram, regente, não abre folha de serviço.")
	_label(_details, giver, &"MutedLabel")
	_details.add_child(HSeparator.new())
	var items := Reputation.stock(id)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_details.add_child(grid)
	for i in quests.size():
		_card(grid, id, i, items, level)
	if id == "court_altarrubra" and level == quests.size() and quests.any(func(q: String) -> bool: return QuestLog.get_status(q) != QuestLog.Status.COMPLETED):
		_note(Lang.t("[b]Herói de Altarrubra[/b] por proclamação da rainha. Os casos que faltam são opcionais."))
	if _no_crown(id):
		_note(Lang.t("O tesouro da corte está sob o selo do regente. Os Ceifeiros de Cinza, ao norte, ainda recebem gente."))
		return
	var room := Lang.t("na sala da guilda") if guild else Lang.t("no palácio")
	_label(_details, Lang.t("Cada missão entregue sobe um rank. Quem vende os itens: %s, %s.") % [Reputation.quartermaster(id), room], &"MutedLabel")

## Altarrubra na regência: a corte não oferece missões nem vende.
func _no_crown(id: String) -> bool:
	return id == "court_altarrubra" and not Story.has_queen()

func _note(text: String) -> void:
	var note := RichTextLabel.new()
	note.bbcode_enabled = true
	note.fit_content = true
	note.scroll_active = false
	note.text = text
	_details.add_child(note)

func _caption(quest: String) -> String:
	if _no_crown(Reputation.faction_for_quest(quest)):
		return Lang.t("Livro fechado")
	return "%s  ·  %s" % [QuestDB.get_quest(quest).name, _progress(quest)]

func _progress(quest: String) -> String:
	match QuestLog.get_status(quest):
		QuestLog.Status.ACTIVE: return Lang.t("Em andamento")
		QuestLog.Status.COMPLETABLE: return Lang.t("Volte para entregar")
		QuestLog.Status.COMPLETED: return Lang.t("Concluída")
	return Lang.t("Opcional") if Reputation.rank("court_altarrubra") == 6 and Reputation.faction_for_quest(quest) == "court_altarrubra" else Lang.t("A iniciar")

## Um posto: a missão que o dá, a peça que ele abre e, do terceiro em diante,
## o privilégio na cidade.
func _card(parent: Control, id: String, i: int, items: Array, level: int) -> void:
	var unlocked := level >= i + 1
	var card := PanelContainer.new()
	card.theme_type_variation = &"InsetPanel"
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.focus_mode = FOCUS_ALL
	card.focus_entered.connect(card.set.bind("self_modulate", Color(1.0, 0.86, 0.5)))
	card.focus_exited.connect(card.set.bind("self_modulate", Color.WHITE))
	parent.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 1)
	card.add_child(body)
	var row := HBoxContainer.new()
	body.add_child(row)
	var rank := _label(row, "Rank %d  ·  %s" % [i + 1, Reputation.rank_name(id, i + 1)], &"HeaderLabel")
	rank.size_flags_horizontal = SIZE_EXPAND_FILL
	var status := _label(row, Lang.t("Liberado") if unlocked else Lang.t("Bloqueado"), &"MutedLabel")
	if unlocked:
		status.add_theme_color_override("font_color", GREEN)
	var quest: String = Reputation.quest_ids(id)[i]
	_wrap(_label(body, _caption(quest), &"MutedLabel"))
	for entry: Dictionary in items:
		if int(entry.rank) == i + 1:
			_reward(body, entry)
	var perk := Reputation.perk_text(id, i + 1)
	if not perk.is_empty():
		var label := _wrap(_label(body, Lang.t("Privilégio: ") + perk))
		if unlocked:
			label.add_theme_color_override("font_color", GREEN)

func _wrap(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _reward(parent: Control, entry: Dictionary) -> void:
	var item := String(entry.item_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	_icon(row, SpriteLookup.for_item(item), 48)
	var description := VBoxContainer.new()
	description.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(description)
	var top := HBoxContainer.new()
	description.add_child(top)
	var title := _wrap(_label(top, ItemDB.get_item(item).name))
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(top, Lang.t("%d ouro") % int(entry.price), &"HeaderLabel")
	title.add_theme_color_override("font_color", Color(ItemDB.tier_color(item)))
	var stats := ItemDB.equip_summary(item)
	if not stats.is_empty():
		_label(description, stats, &"MutedLabel")
	var effects := RichTextLabel.new()
	effects.bbcode_enabled = true
	effects.fit_content = true
	effects.scroll_active = false
	effects.text = "   ".join(ItemEffects.describe_lines(ItemDB.get_effects(item)))
	description.add_child(effects)

func _label(parent: Control, caption: String, style := &"") -> Label:
	var label := Label.new()
	label.theme_type_variation = style
	label.text = caption
	parent.add_child(label)
	return label

func _icon(parent: Control, texture: Texture2D, side: int) -> void:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(side, side)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(icon)
