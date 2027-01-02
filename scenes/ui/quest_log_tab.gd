extends HBoxContainer
## Aba "quests" (Missões) do menu de personagem (v8): diário de missões.
## A lista usa a cor do minimapa para as missões com marcador.
## Foco ou hover mostra detalhes. A, Enter ou clique destaca a missão.

const TAB_ID := "quests"
const INK_GREEN := "#2e7d1f"
const INK_MUTED := "#6e5638"
const INK_GOLD := "#8a5a00"
const INK_MAIN := "#7a2fa8"
const INK_STAR := "#006a94"

var _list: VBoxContainer
var _title: Label
var _body: RichTextLabel
var _selected := ""
## Só para contratos do dia; pede um segundo toque.
var _abandon := Button.new()
var _sure := false
## A mesma lista mostra as missões ou as crônicas lidas (Story).
var _chronicles := false
var _pages: Array[Button] = []
var _lore_id := ""

func _init() -> void:
	name = "QuestsTab"
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	add_child(left)
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 6)
	left.add_child(pages)
	var group := ButtonGroup.new()
	for i in 2:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = i == 0
		b.pressed.connect(show_chronicles.bind(i == 1))
		pages.add_child(b)
		_pages.append(b)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"InsetPanel"
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(frame)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	frame.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	var right := PanelContainer.new()
	right.theme_type_variation = &"InsetPanel"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	_title = Label.new()
	_title.theme_type_variation = &"HeaderLabel"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_title)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.focus_mode = Control.FOCUS_NONE
	rv.add_child(_body)
	_abandon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_abandon.pressed.connect(_on_abandon)
	rv.add_child(_abandon)

func get_tab_content() -> Control:
	return self

func on_tab_shown() -> void:
	refresh()
	var first := UIFocus.find_first(_list)
	# Lista vazia: sem foco nenhum o controle não sai do lugar.
	UIFocus.grab_deferred(first if first else _pages[1 if _chronicles else 0])

## Em destaque, demais em andamento e concluídas, estas agrupadas por lugar.
func quest_ids() -> Array[String]:
	var out: Array[String] = QuestLog.get_active_ids()
	var by_place := {}
	for id in QuestDB.all_ids():
		if QuestLog.get_status_string(String(id)) == "completed":
			by_place.get_or_add(place_of(String(id)), []).append(String(id))
	for place: String in by_place:
		out.append_array(by_place[place])
	return out

## Lugar de quem pediu, para agrupar as concluídas.
func place_of(id: String) -> String:
	if id.begins_with("star_"):
		return Lang.t("A estrela caída")
	var asked := String(QuestDB.get_quest(id).get("return_to", ""))
	for city: String in Reputation.CITIES.values():
		if asked.contains(city):
			return city
	return asked.get_slice(", ", asked.get_slice_count(", ") - 1) if asked.contains(", ") else Lang.t("Bastião do Carvalho")

func show_chronicles(on: bool) -> void:
	_chronicles = on
	_pages[1 if on else 0].set_pressed_no_signal(true)
	refresh()

func _header(text: String, kind := &"HeaderLabel") -> void:
	var l := Label.new()
	l.theme_type_variation = kind
	l.text = text
	_list.add_child(l)

## Crônicas lidas, por assunto, na ordem de Story.CATEGORIES.
func _refresh_chronicles() -> void:
	_abandon.hide()
	var by := {}
	for id: String in Story.lore():
		by.get_or_add(Story.entry(id).category, []).append(id)
	var first := ""
	for category: String in Story.CATEGORIES:
		var all: Array = by.get(category, [])
		var known := all.filter(Story.is_read)
		if known.is_empty():
			continue
		_header(Lang.t("%s (%d de %d)") % [Story.CATEGORIES[category], known.size(), all.size()] if category not in ["pista", "lembranca"] else "%s (%d)" % [Story.CATEGORIES[category], known.size()])
		for id: String in known:
			if first.is_empty():
				first = id
			var b := Button.new()
			b.theme_type_variation = &"SlotButton"
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.text = String(Story.entry(id).title)
			b.focus_entered.connect(_show_lore.bind(id))
			b.mouse_entered.connect(_show_lore.bind(id))
			b.pressed.connect(_show_lore.bind(id))
			_list.add_child(b)
	_show_lore(_lore_id if Story.is_read(_lore_id) else first)

func _show_lore(id: String) -> void:
	_lore_id = id
	if id.is_empty():
		_title.text = Lang.t("Crônicas")
		_body.text = Lang.t("[color=%s]Livros, placas, papéis e objetos com um losango azul contam a história do mundo. O que você ler fica guardado aqui.[/color]") % INK_MUTED
		return
	var e := Story.entry(id)
	_title.text = String(e.title)
	_body.text = "\n\n".join(e.lines)
	if e.has("place"):
		_body.text += "\n\n[color=%s]%s[/color]" % [INK_MUTED, e.place]

func _enter_tree() -> void:
	if not InputHints.device().changed.is_connected(_on_device_changed):
		InputHints.device().changed.connect(_on_device_changed)

func _on_device_changed() -> void:
	if is_visible_in_tree():
		refresh()

func refresh() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_pages[0].text = Lang.t("Missões")
	_pages[1].text = Lang.t("Crônicas (%d)") % Story.read.size()
	if _chronicles:
		_refresh_chronicles()
		return
	var active := QuestLog.get_active_ids()
	var ids := quest_ids()
	if ids.is_empty():
		var l := Label.new()
		l.theme_type_variation = &"MutedLabel"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.text = Lang.t("Nenhuma missão ainda. Procure pessoas com um ! nas cidades e pelas estradas.")
		_list.add_child(l)
	var header_done := false
	var place := ""
	for i in ids.size():
		var id := ids[i]
		var done := not active.has(id)
		if done and not header_done:
			header_done = true
			var h := Label.new()
			h.theme_type_variation = &"HeaderLabel"
			h.text = Lang.t("Concluídas (%d)") % (ids.size() - active.size())
			_list.add_child(h)
		elif i == 0:
			var h := Label.new()
			h.theme_type_variation = &"HeaderLabel"
			h.text = Lang.t("Em andamento")
			_list.add_child(h)
		if done and place_of(id) != place:
			place = place_of(id)
			var l := Label.new()
			l.theme_type_variation = &"MutedLabel"
			l.text = place
			_list.add_child(l)
		var b := Button.new()
		b.theme_type_variation = &"SlotButton"
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var qname := String(QuestDB.get_quest(id).get("name", id))
		b.text = ("✓ " if done else "") + qname
		if not done and i < QuestLog.TRACKER_LIMIT:
			var col := QuestTarget.color_for_index(i)
			for k in ["font_color", "font_hover_color", "font_focus_color"]:
				b.add_theme_color_override(k, col.lightened(0.25))
		elif done:
			b.add_theme_color_override("font_color", Color(0.75, 0.7, 0.6))
		b.focus_entered.connect(_show.bind(id))
		b.mouse_entered.connect(_show.bind(id))
		b.pressed.connect(_select_quest.bind(id))
		_list.add_child(b)
	if _selected.is_empty() or not ids.has(_selected):
		_selected = ids[0] if not ids.is_empty() else ""
	_show(_selected)

func _select_quest(id: String) -> void:
	if id == QuestLog.get_active_id() or QuestLog.get_status_string(id) == "completed":
		_show(id)
		return
	QuestLog.track(id)
	on_tab_shown()

func _show(quest_id: String) -> void:
	_selected = quest_id
	_sure = false
	_abandon.text = Lang.t("Abandonar contrato")
	_abandon.visible = QuestDB.has_quest(quest_id) and QuestDB.get_quest(quest_id).get("dynamic", false)
	if quest_id.is_empty():
		_title.text = Lang.t("Missões")
		_body.text = Lang.t("[color=%s]As missões aceitas aparecem aqui, com o objetivo, o progresso e a recompensa.[/color]") % INK_MUTED
		return
	var q := QuestDB.get_quest(quest_id)
	_title.text = String(q.get("name", quest_id))
	var lines: Array[String] = []
	match QuestDB.story_line(quest_id):
		"main":
			lines.append(Lang.t("[color=%s][b]Missão principal:[/b] leva a um dos finais.[/color]") % INK_MAIN)
		"star":
			lines.append(Lang.t("[color=%s][b]A estrela caída:[/b] leva a um dos finais.[/color]") % INK_STAR)
	lines.append(String(q.get("description", "")))
	lines.append("")
	var status := QuestLog.get_status_string(quest_id)
	match status:
		"completed":
			lines.append(Lang.t("[color=%s][b]Concluída.[/b][/color]") % INK_GREEN)
		"completable":
			lines.append(Lang.t("[color=%s][b]Objetivo cumprido — volte para entregar![/b][/color]") % INK_GOLD)
		_:
			if QuestDB.steps(quest_id).size() == 1:
				lines.append(Lang.t("[b]Progresso:[/b] ") + QuestLog.describe_progress(quest_id))
	if QuestDB.steps(quest_id).size() > 1:
		lines.append_array(_step_lines(quest_id, status == "active"))
	var giver := String(q.get("return_to", ""))
	if giver.is_empty():
		giver = _npc_name(String(q.get("giver_npc_id", "")))
	if not giver.is_empty():
		lines.append(Lang.t("[b]Quem pediu:[/b] ") + giver)
	var reward := QuestDB.reward_text(quest_id, QuestLog.choice_of(quest_id))
	if not reward.is_empty():
		lines.append(Lang.t("[b]Recompensa:[/b] ") + reward)
	if status != "completed":
		lines.append("")
		if quest_id == QuestLog.get_active_id():
			lines.append(Lang.t("[color=%s]Em destaque no minimapa.[/color]") % INK_GREEN)
		else:
			lines.append(InputHints.pick(Lang.t("Pressione Enter ou clique na missão para destacá-la no minimapa."),
				Lang.t("Pressione A na missão para destacá-la no minimapa.")))
	_body.text = "\n".join(lines)

## Etapas cumpridas e a atual. As próximas só contam no total.
func _step_lines(quest_id: String, active: bool) -> Array[String]:
	var steps := QuestDB.steps(quest_id)
	var at := QuestLog.step_index(quest_id) if active else steps.size()
	var out: Array[String] = []
	if active:
		out.append(Lang.t("[b]Etapa %d de %d[/b]") % [at + 1, steps.size()])
	for i in at:
		if not QuestLog.step_applies(quest_id, steps[i]):
			continue
		out.append("[color=%s]✓ %s[/color]" % [INK_MUTED, QuestLog.step_name(steps[i])])
	if active:
		out.append("[b]• %s[/b]" % QuestLog.describe_progress(quest_id))
	var choice := QuestLog.choice_text(quest_id)
	if not choice.is_empty():
		out.append(Lang.t("[b]Sua decisão:[/b] ") + choice)
	return out

func _on_abandon() -> void:
	if not _sure:
		_sure = true
		_abandon.text = Lang.t("Abandonar mesmo?")
		return
	QuestLog.abandon(_selected)
	_selected = ""
	on_tab_shown()

func _npc_name(npc_id: String) -> String:
	if npc_id.is_empty() or not is_inside_tree():
		return ""
	for n in get_tree().get_nodes_in_group("npc"):
		if String(n.get("npc_id")) == npc_id:
			return String(n.get("npc_name"))
	return ""
