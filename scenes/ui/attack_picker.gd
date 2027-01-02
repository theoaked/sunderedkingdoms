extends CanvasLayer
## Seletor do ATAQUE PADRÃO (v8, Agente K). O ataque padrão é o que sai no
## clique esquerdo / RT (ação `attack`) — ver SpellCaster.primary.
##
## Criado em runtime pelo player (`_spawn_ui`, nó "AttackPicker" na cena
## Main). Quem abre: clique no slot "Ataque" da barra de magias
## (spell_bar.gd) e o botão "Ataque padrão" da árvore de talentos. API:
##   `AttackPicker.open_picker()` — via grupo:
##   `get_tree().get_first_node_in_group("attack_picker").open_picker()`.
##
## Lista os ataques básicos da classe + magias conhecidas
## (SpellCaster.primary_options). Escolher = `set_primary` + toast. Pausa o
## jogo via UIPause enquanto aberto (pode abrir por cima de outro painel
## pausado, ex: talentos — devolve o foco a ele ao fechar). Teclado, mouse
## e gamepad (foco nos botões; B/Esc fecha).
##
## v12: magias que exigem arma ausente (`requires_weapon`, ex. arco) não
## entram na lista; se o ataque escolhido é uma delas, uma linha desabilitada
## avisa que ele volta ao reequipar a arma (enquanto isso sai o Golpe).

const PANEL_WIDTH := 420.0
const Summon := preload("res://scripts/abilities/summon.gd")

## Escolhendo o contragolpe (SpellCaster.get_counter), não o ataque padrão.
var _counter := false
## Escolhendo a ordem das invocações (summon.gd).
var _orders := false
var _hint: Label
var _list: VBoxContainer
var _scroll: ScrollContainer
var _title: Label
var _prev_focus: Control

func _ready() -> void:
	add_to_group("attack_picker")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 12
	_build()
	InputHints.device().changed.connect(func() -> void:
		if visible and not _orders:
			_write_hint())
	hide()

func _write_hint() -> void:
	_hint.text = Lang.t("Depois de uma esquiva perfeita, o ataque padrão corpo a corpo solta o que estiver aqui.") if _counter \
		else Lang.t("Sai no %s (segure para repetir). Escolha um ataque básico ou uma magia que você conhece.") \
			% InputHints.pick(Lang.t("clique esquerdo"), "RT")

func is_open() -> bool:
	return visible

func open_picker(counter := false) -> void:
	var caster := _caster()
	# v9: sem classe — basta existir o SpellCaster do player.
	if caster == null:
		return
	var vp := get_viewport()
	_prev_focus = vp.gui_get_focus_owner() if vp else null
	_counter = counter
	_title.text = Lang.t("Contragolpe") if counter else Lang.t("Ataque padrão")
	_write_hint()
	show()
	UIPause.acquire(self)
	_refresh()

func open_orders() -> void:
	open_picker(true)
	if not visible:
		return
	_orders = true
	_title.text = Lang.t("Ordem das invocações")
	_hint.text = Lang.t("Vale na hora para todos os aliados que você chamou.")
	_refresh()

func close() -> void:
	if not visible:
		return
	hide()
	_orders = false
	UIPause.release(self)
	if _prev_focus != null and is_instance_valid(_prev_focus) and _prev_focus.is_visible_in_tree():
		UIFocus.grab_deferred(_prev_focus)
	else:
		get_viewport().gui_release_focus()
	_prev_focus = null

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	_title = Label.new()
	_title.theme_type_variation = &"TitleLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title)
	_hint = Label.new()
	_hint.theme_type_variation = &"MutedLabel"
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(PANEL_WIDTH - 24, 0)
	vbox.add_child(_hint)
	# Com muitas magias aprendidas a lista passa da tela: rola (o foco do
	# teclado/gamepad arrasta a rolagem junto — follow_focus).
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	vbox.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	var close_b := Button.new()
	InputHints.bind(close_b, func() -> void: close_b.text = InputHints.adapt(Lang.t("Fechar (Esc / B)")))
	close_b.pressed.connect(close)
	vbox.add_child(close_b)

func _refresh() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var caster := _caster()
	if caster == null:
		return
	if _orders:
		_list_orders(caster)
		return
	if _counter:
		_list_counters(caster)
		return
	var current := caster.get_primary()
	var focus_b: Button = null
	for sid in caster.primary_options():
		var sp := SpellDB.get_spell(sid)
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = SpriteLookup.for_spell(sid)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 24)
		b.text = "%s%s — %s" % [String(sp.get("name", sid)), Lang.t("  (atual)") if sid == current else "", describe(sp, caster)]
		b.set_meta("spell_id", sid)
		b.pressed.connect(_choose.bind(sid))
		if sid == current:
			b.modulate = Color(1.0, 0.92, 0.55)
			focus_b = b
		_list.add_child(b)
	var chosen := caster.chosen_primary()
	if chosen != current and SpellDB.has_spell(chosen):
		var note := Button.new()
		note.name = "HiddenPrimary"
		note.disabled = true
		note.focus_mode = Control.FOCUS_NONE
		note.alignment = HORIZONTAL_ALIGNMENT_LEFT
		note.text = Lang.t("%s (escolhido) — %s Até lá sai o %s.") % [String(SpellDB.get_spell(chosen).get("name", chosen)),
			caster.weapon_block_reason(chosen), String(SpellDB.get_spell(current).get("name", current))]
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(note)
	_fit_scroll.call_deferred()
	if focus_b:
		UIFocus.grab_deferred(focus_b)
	else:
		UIFocus.focus_first(_list)

func _list_orders(caster: SpellCaster) -> void:
	for order: String in Summon.ORDERS:
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.text = "%s%s — %s" % [order_name(order), Lang.t("  (atual)") if order == Summon.order else "", Lang.t("dano inteiro, cada aliado por si") if order == "attack" \
			else Lang.t("batem com metade da força, e o mais perto recebe 35% de cada golpe que você levar")]
		b.set_meta("spell_id", order)
		b.pressed.connect(func():
			caster.set_order(order)
			EventBus.toast_requested.emit(Lang.t("Invocações: %s") % order_name(order))
			close())
		_list.add_child(b)
		if order == Summon.order:
			b.modulate = Color(1.0, 0.92, 0.55)
			UIFocus.grab_deferred(b)
	_fit_scroll.call_deferred()

static func order_name(order: String) -> String:
	return Lang.t("Proteger") if order == "guard" else Lang.t("Atacar")

## O golpe padrão, os contragolpes liberados e, apagados, os que faltam.
func _list_counters(caster: SpellCaster) -> void:
	var current := caster.get_counter()
	var basic := caster.get_primary()
	var focus_b := _counter_row(SpellCaster.COUNTER_BASIC, basic, Lang.t("o seu ataque padrão, 50% mais forte"), current.is_empty())
	for id in caster.counter_options():
		var b := _counter_row(id, id, String(SpellDB.get_spell(id).get("counter_text", "")), id == current)
		if id == current:
			focus_b = b
	for id in SpellDB.all_ids():
		if SpellCaster.is_counter(id) and not caster.counter_options().has(id):
			var area := String(PerkSystem.get_perk(PerkSystem.spell_perk(id)).get("area", ""))
			var locked := _counter_row(id, id, Lang.t("talento em %s") % area, false)
			locked.disabled = true
			locked.focus_mode = Control.FOCUS_NONE
	_fit_scroll.call_deferred()
	UIFocus.grab_deferred(focus_b)

func _counter_row(choice: String, spell_id: String, text: String, current: bool) -> Button:
	var b := Button.new()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.icon = SpriteLookup.for_spell(spell_id)
	b.add_theme_constant_override("icon_max_width", 24)
	b.text = "%s%s — %s" % [String(SpellDB.get_spell(spell_id).get("name", spell_id)), Lang.t("  (atual)") if current else "", text]
	b.set_meta("spell_id", choice)
	b.pressed.connect(_choose.bind(choice))
	if current:
		b.modulate = Color(1.0, 0.92, 0.55)
	_list.add_child(b)
	return b

## Altura da lista = conteúdo, até ~60% da tela (o resto rola).
func _fit_scroll() -> void:
	if not is_instance_valid(_scroll):
		return
	var max_h := get_viewport().get_visible_rect().size.y * 0.6
	_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y, max_h)

## Resumo curto: tipo, custo e recarga.
static func describe(sp: Dictionary, caster: SpellCaster) -> String:
	var kind: String = {"melee": Lang.t("corpo a corpo"), "projectile": Lang.t("projétil"), "area": Lang.t("área"),
		"self_heal": Lang.t("cura"), "buff": Lang.t("bônus"), "ability": Lang.t("habilidade")}.get(String(sp.get("type", "")), "?")
	var res: String = {"mana": "mana", "stamina": Lang.t("vigor")}.get(String(sp.get("resource", "")), "")
	var cost := int(round(caster.effective_cost(sp))) if caster else int(sp.get("cost", 0))
	var cost_txt := Lang.t("sem custo") if cost <= 0 else "%d %s" % [cost, res]
	if String(sp.get("type", "")) == "melee":
		cost_txt = Lang.t("vigor da classe")
	return Lang.t("%s, %s, %s s") % [kind, cost_txt, String.num(float(sp.get("cooldown", 0.5)), 2)]

func _choose(spell_id: String) -> void:
	var caster := _caster()
	if _counter:
		if caster and caster.set_counter(spell_id):
			var shown := caster.get_counter() if not caster.get_counter().is_empty() else caster.get_primary()
			EventBus.toast_requested.emit(Lang.t("Contragolpe: %s") % String(SpellDB.get_spell(shown).get("name", shown)))
		close()
		return
	if caster and caster.set_primary(spell_id):
		EventBus.toast_requested.emit(Lang.t("Ataque padrão: %s") % String(SpellDB.get_spell(spell_id).get("name", spell_id)))
	close()

func _caster() -> SpellCaster:
	var player := get_tree().get_first_node_in_group("player")
	return player.get_node_or_null("SpellCaster") as SpellCaster if player else null
