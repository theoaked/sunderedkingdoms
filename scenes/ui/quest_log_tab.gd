extends HBoxContainer
## Aba "quests" (Missões) do menu de personagem (v8): diário de missões.
## A lista usa a cor do minimapa para as missões com marcador.
## Foco ou hover mostra detalhes. A, Enter ou clique destaca a missão.

const TAB_ID := "quests"
const INK_GREEN := "#2e7d1f"
const INK_MUTED := "#6e5638"
const INK_GOLD := "#8a5a00"

var _list: VBoxContainer
var _title: Label
var _body: RichTextLabel
var _selected := ""
## Só para contratos do dia; pede um segundo toque.
var _abandon := Button.new()
var _sure := false

func _init() -> void:
	name = "QuestsTab"
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	add_child(left)
	var lt := Label.new()
	lt.theme_type_variation = &"TitleLabel"
	lt.text = "Diário de missões"
	left.add_child(lt)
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
	if first:
		UIFocus.grab_deferred(first)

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
		return "A estrela caída"
	var asked := String(QuestDB.get_quest(id).get("return_to", ""))
	for city: String in Reputation.CITIES.values():
		if asked.contains(city):
			return city
	return asked.get_slice(", ", asked.get_slice_count(", ") - 1) if asked.contains(", ") else "Bastião do Carvalho"

func refresh() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var active := QuestLog.get_active_ids()
	var ids := quest_ids()
	if ids.is_empty():
		var l := Label.new()
		l.theme_type_variation = &"MutedLabel"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.text = "Nenhuma missão ainda. Procure pessoas com um ! nas cidades e pelas estradas."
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
			h.text = "Concluídas (%d)" % (ids.size() - active.size())
			_list.add_child(h)
		elif i == 0:
			var h := Label.new()
			h.theme_type_variation = &"HeaderLabel"
			h.text = "Em andamento"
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
	_abandon.text = "Abandonar contrato"
	_abandon.visible = QuestDB.has_quest(quest_id) and QuestDB.get_quest(quest_id).get("dynamic", false)
	if quest_id.is_empty():
		_title.text = "Missões"
		_body.text = "[color=%s]As missões aceitas aparecem aqui, com o objetivo, o progresso e a recompensa.[/color]" % INK_MUTED
		return
	var q := QuestDB.get_quest(quest_id)
	_title.text = String(q.get("name", quest_id))
	var lines: Array[String] = []
	lines.append(String(q.get("description", "")))
	lines.append("")
	var status := QuestLog.get_status_string(quest_id)
	match status:
		"completed":
			lines.append("[color=%s][b]Concluída.[/b][/color]" % INK_GREEN)
		"completable":
			lines.append("[color=%s][b]Objetivo cumprido — volte para entregar![/b][/color]" % INK_GOLD)
		_:
			if QuestDB.steps(quest_id).size() == 1:
				lines.append("[b]Progresso:[/b] " + QuestLog.describe_progress(quest_id))
	if QuestDB.steps(quest_id).size() > 1:
		lines.append_array(_step_lines(quest_id, status == "active"))
	var giver := String(q.get("return_to", ""))
	if giver.is_empty():
		giver = _npc_name(String(q.get("giver_npc_id", "")))
	if not giver.is_empty():
		lines.append("[b]Quem pediu:[/b] " + giver)
	var reward := QuestDB.reward_text(quest_id, QuestLog.choice_of(quest_id))
	if not reward.is_empty():
		lines.append("[b]Recompensa:[/b] " + reward)
	if status != "completed":
		lines.append("")
		if quest_id == QuestLog.get_active_id():
			lines.append("[color=%s]Em destaque no minimapa.[/color]" % INK_GREEN)
		else:
			lines.append("Pressione A ou Enter ou clique na missão para destacá-la no minimapa.")
	_body.text = "\n".join(lines)

## Etapas cumpridas e a atual. As próximas só contam no total.
func _step_lines(quest_id: String, active: bool) -> Array[String]:
	var steps := QuestDB.steps(quest_id)
	var at := QuestLog.step_index(quest_id) if active else steps.size()
	var out: Array[String] = []
	if active:
		out.append("[b]Etapa %d de %d[/b]" % [at + 1, steps.size()])
	for i in at:
		if steps[i].has("if") and String(steps[i]["if"]) != QuestLog.choice_of(quest_id):
			continue
		out.append("[color=%s]✓ %s[/color]" % [INK_MUTED, QuestLog.step_name(steps[i])])
	if active:
		out.append("[b]• %s[/b]" % QuestLog.describe_progress(quest_id))
	var choice := QuestLog.choice_text(quest_id)
	if not choice.is_empty():
		out.append("[b]Sua decisão:[/b] " + choice)
	return out

func _on_abandon() -> void:
	if not _sure:
		_sure = true
		_abandon.text = "Abandonar mesmo?"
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
