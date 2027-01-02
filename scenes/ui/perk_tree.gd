extends CanvasLayer
## Aba "Talentos": a roda única do PerkSystem, no espírito de Path of Exile.
## As 16 classes ficam na borda e tudo se liga em direção ao centro.
##
## Layout (cabe em 1280×720 dentro do CharacterMenu; 1920×1080 escala igual):
##   topo:     título · busca · filtro por skill · "Ir para…" · pontos · Resetar
##   meio:     a RODA (skill_wheel.gd), com o trecho em que se está e o próximo
##             anel a abrir. Formas: octógono = origem, círculo pequeno =
##             talento, círculo grande = notável, hexágono = técnica (com os
##             pontinhos do rank), losango = pedra-chave. Verde dá para comprar,
##             dourado já é seu, o resto fica na cor da classe.
##   direita:  detalhes do talento, o caminho até ele e Comprar / Comprar
##             caminho / Nascer aqui / Colocar na barra
##   rodapé:   "Ataque" (abre o AttackPicker), Contragolpe, barra e magias
##             conhecidas fora da barra
##
## Mouse: passar por cima mostra o talento; clicar compra se ele estiver ligado
## aos seus, senão fixa e mostra o caminho. Técnica comprada e fora da barra:
## clicar escolhe o espaço. Barra cheia ao comprar técnica →
## PerkSystem.spell_needs_slot → modo "escolher espaço".
## Controle: D-pad anda de talento em talento, A compra (ou leva ao botão do
## caminho), B sai da roda para o topo; analógico direito move, LT/RT
## aproximam, L3 alterna a visão geral.
## Teclado: `/` ou Ctrl+F busca (Enter pula para o próximo achado), F troca o
## filtro, +/- aproximam. No controle, Y troca o filtro.
##
## Sem nenhum ponto gasto dá para nascer em outra origem ("Nascer aqui").
##
## É a aba "talents" do menu de personagem (CharacterMenu). Sem menu, abre
## sozinha (P / Start).

const TAB_ID := "talents"
const DETAILS_W := 292.0
const STANDALONE_SIZE := Vector2(1220, 640)
const STICK_PAN_SPEED := 820.0
const STICK_DEADZONE := 0.22

const Summon := preload("res://scripts/abilities/summon.gd")
const AttackPickerScript := preload("res://scenes/ui/attack_picker.gd")
const SkillWheel := preload("res://scenes/ui/skill_wheel.gd")

const COLOR_MAXED := Color(1.0, 0.82, 0.35)
const COLOR_AVAILABLE := Color(0.55, 1.0, 0.55)
## Tintas (texto sobre pergaminho).
const INK_GREEN := Color("2e7d1f")
const INK_GOLD := Color("8a5a00")
const INK_MUTED := Color("6e5638")
const INK_RED := Color("b0281a")
const RUNE_GOLD := Color("e8b65a")
const TEXT_DIM := Color("b3a58d")
static var KIND_NAMES := Lang.dict({
	"start": "Origem", "small": "Talento", "notable": "Talento notável",
	"active": "Técnica", "keystone": "Pedra-chave",
})

## Ícone da passiva pelo 1º efeito com ícone ("item:id" / "spell:id").
const EFFECT_ICONS := {
	"vs_burning_pct": "spell:fire_bolt",
	"vs_cold_pct": "spell:ice_lance",
	"vs_wet_pct": "spell:static_storm",
	"vs_poisoned_pct": "spell:toxic_cloud",
	"vs_bleeding_pct": "spell:assassin_hemorrhage",
	"vs_marked_pct": "spell:weakness_curse",
	"vs_slowed_pct": "spell:star_light",
	"far_mark_time": "item:short_bow",
	"react_heal_pct": "spell:renew",
	"react_barrier_pct": "spell:arcane_shield",
	"react_mana_pct": "spell:mana_shield",
	"react_stamina_pct": "spell:quick_recovery",
	"react_speed_pct": "spell:monk_wind_step",
	"react_power_pct": "spell:prism_shards",
	"state_duration_pct": "spell:sea_of_flames",
	"ice_lance_ground": "spell:ice_lance",
	"fire_bolt_ground_pct": "spell:fire_bolt",
	"area_radius_pct": "spell:area_reach", "zone_duration_pct": "spell:zone_linger",
	"zone_power_pct": "spell:zone_force", "zone_rate_pct": "spell:zone_pace",
	"technique_cooldown_pct": "spell:quick_recovery",
	"max_hp": "item:health_potion", "hp_regen": "item:healing_herb", "kill_heal": "spell:heal_self",
	"max_mana": "item:mana_potion", "mana_regen": "item:small_mana_potion", "kill_mana": "spell:mana_theft",
	"max_stamina": "item:stamina_potion", "stamina_regen": "item:stamina_potion",
	"magic_damage_pct": "spell:magic_bolt", "melee_damage_pct": "spell:melee_strike",
	"ranged_damage_pct": "spell:arrow_shot", "crit_chance": "item:iron_dagger",
	"summon_power": "spell:raise_skeleton", "summon_defense": "spell:raise_skeleton",
	"summon_limit": "spell:raise_skeleton", "summon_duration_pct": "spell:raise_skeleton",
	"defense": "item:iron_shield", "damage_reduction_pct": "spell:iron_skin",
	"curse_power": "spell:weakness_curse", "drain_power": "spell:life_drain",
	"move_speed_pct": "item:swift_boots", "stealth_speed_pct": "item:swift_boots",
	"aura_power_pct": "spell:battle_cry", "bleed_pct": "spell:assassin_hemorrhage",
	"bleed_chance": "spell:assassin_hemorrhage", "punch_damage_pct": "spell:punch",
	"punch_speed_pct": "spell:punch", "death_explosion": "spell:cataclysm",
	"form_duration_pct": "spell:wolf_form", "chain_jumps": "spell:chain_lightning",
	"heal_power": "spell:great_heal", "enchant_power_pct": "spell:warrior_flame_blade",
	"enchant_duration": "spell:warrior_flame_blade", "dodge_chance": "spell:archer_roll",
	"stealth_duration": "spell:thief_vanish", "stealth_bonus_pct": "spell:thief_vanish",
	"backstab_pct": "spell:assassin_backstab", "blink_range": "spell:assassin_shadow_step",
	"trap_max": "spell:archer_snare_trap", "trap_power_pct": "spell:archer_snare_trap",
	"cost_reduction_pct": "item:apprentice_tome", "portal_return": "spell:town_portal",
	"self_resurrect": "spell:blessing", "resurrect_cd_pct": "spell:blessing",
	"resurrect_hp_pct": "spell:blessing", "taunt_duration": "spell:knight_taunt",
	"taunt_weaken_pct": "spell:knight_taunt", "whirl_ticks": "spell:whirlwind",
	"counter_pct": "spell:warrior_riposte", "multishot_extra": "spell:archer_multishot",
	"rain_waves": "spell:arrow_rain", "mana_shield_pct": "spell:mana_shield",
}

var _filter_skill: String = ""        # "" = todas
var _search: String = ""
var _reset_armed := false
# Modo "colocar magia na barra": spell_id esperando um slot.
var _place_spell: String = ""
# Modo "trocar slots": índice do primeiro slot escolhido (-1 = nenhum).
var _swap_from: int = -1
# Pedido de abrir enquanto outro painel pausava o jogo.
var _pending_place: String = ""
var _pending_open: bool = false

var _root: Control
var _content: Control
var _search_edit: LineEdit
var _filter_opt: OptionButton
var _goto_opt: OptionButton
var _points_label: Label
var _reset_button: Button
var _wheel: SkillWheel
var _area_label: Label
var _ring_label: Label
var _detail_icon: Control
var _detail_name: Label
var _detail_kind: Label
var _detail_pips: Control
var _detail_body: RichTextLabel
var _buy_button: Button
var _place_button: Button
var _hint_label: Label
var _slots_row: HBoxContainer
var _extra_row: HBoxContainer
var _primary_button: Button
var _counter_button: Button
var _orders_button: Button
var _orders_section: Control
var _close_button: Button
var _menu: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 8
	_build()
	hide()
	EventBus.perk_tree_requested.connect(_on_tree_requested)
	EventBus.loadout_changed.connect(_on_loadout_changed)
	PerkSystem.spell_needs_slot.connect(_on_spell_needs_slot)
	PerkSystem.perks_changed.connect(_on_perks_changed)
	PerkSystem.points_changed.connect(func(_p): _on_perks_changed())
	add_to_group("character_menu_tab")
	_register_with_menu.call_deferred()

func is_open() -> bool:
	if _menu:
		return _menu.is_tab_open(TAB_ID)
	return visible

# --- Aba do CharacterMenu ----------------------------------------------------

func _register_with_menu() -> void:
	var m := CharacterMenu.instance()
	if m and _menu == null:
		m.register_tab(TAB_ID, self)

func get_tab_content() -> Control:
	return _content

func attach_menu(menu: Node) -> void:
	_menu = menu
	_close_button.visible = false
	_content.custom_minimum_size = Vector2.ZERO
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if visible:
		hide()
		UIPause.release(self)

## v9: sem classe — basta existir um player.
func can_show_tab() -> bool:
	return get_tree().get_first_node_in_group("player") != null

func tab_unavailable_reason() -> String:
	return Lang.t("Crie o personagem primeiro.")

func on_tab_shown() -> void:
	_place_spell = ""
	_swap_from = -1
	_show_content()

func on_tab_hidden() -> void:
	_place_spell = ""
	_swap_from = -1
	_reset_armed = false
	_wheel.release_drag()

## A busca e os modos de edição da barra têm prioridade sobre a navegação.
func tab_cancel(event: InputEvent = null) -> bool:
	if _search_edit.has_focus() or _buy_button.has_focus() or _place_button.has_focus():
		_wheel.grab_focus()
		return true
	if not _place_spell.is_empty() or _swap_from >= 0:
		_place_spell = ""
		_swap_from = -1
		_refresh_loadout()
		UIFocus.grab_deferred(_wheel)
		return true
	# No controle, B sai da roda; de fora dela, fecha o menu.
	if event is InputEventJoypadButton and _wheel.has_focus():
		_goto_opt.grab_focus()
		return true
	return false

## Teclas próprias da aba (o menu repassa o que ninguém usou).
func tab_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_SLASH or (k.physical_keycode == KEY_F and k.ctrl_pressed):
			_search_edit.grab_focus()
			return true
		if k.physical_keycode == KEY_F:
			cycle_filter(1)
			return true
		if k.physical_keycode in [KEY_EQUAL, KEY_KP_ADD]:
			_wheel.zoom_by(SkillWheel.ZOOM_STEP)
			return true
		if k.physical_keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
			_wheel.zoom_by(1.0 / SkillWheel.ZOOM_STEP)
			return true
	if event is InputEventJoypadButton and event.pressed:
		var jb := (event as InputEventJoypadButton).button_index
		if jb == JOY_BUTTON_Y:
			cycle_filter(1)
			return true
		if jb == JOY_BUTTON_LEFT_STICK:
			_wheel.toggle_overview()
			return true
	return false

## Outro painel modal (loja, saque...) pausando o jogo?
func _blocked() -> bool:
	if _menu:
		return not _menu.is_open() and UIPause.is_blocked(_menu)
	return UIPause.is_blocked(self) and not visible

# --- Abrir / fechar ----------------------------------------------------------

func open(place_spell_id: String = "") -> void:
	if not can_show_tab():
		return
	if _blocked():
		_pending_open = true
		if not place_spell_id.is_empty():
			_pending_place = place_spell_id
		return
	_pending_open = false
	_pending_place = ""
	if _menu:
		if _menu.open_tab(TAB_ID) and not place_spell_id.is_empty():
			_enter_place_mode(place_spell_id)
		return
	_place_spell = place_spell_id
	_swap_from = -1
	show()
	UIPause.acquire(self)
	_show_content()

## Redesenha e põe o foco.
func _show_content() -> void:
	if _wheel.selected.is_empty():
		select_node(PerkSystem.start_of(PerkSystem.origin))
	_refresh()
	if _place_spell.is_empty():
		UIFocus.grab_deferred(_wheel)
	else:
		UIFocus.focus_first(_slots_row)

func close() -> void:
	if _menu:
		if _menu.is_tab_open(TAB_ID):
			_menu.close()
		return
	if not visible:
		return
	_place_spell = ""
	_swap_from = -1
	hide()
	get_viewport().gui_release_focus()
	UIPause.release(self)

func _process(delta: float) -> void:
	if _pending_open and not is_open() and not _blocked():
		open(_pending_place)
	if not (is_open() and _wheel.is_visible_in_tree()):
		return
	# Analógico direito arrasta; LT afasta e RT aproxima (o R3 é do mapa).
	var stick := Vector2.ZERO
	var trig := 0.0
	for dev in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y))
		if v.length() > stick.length():
			stick = v
		trig += Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT)
	if stick.length() > STICK_DEADZONE:
		_wheel.pan_by(-stick * STICK_PAN_SPEED * delta)
	if absf(trig) > 0.3:
		_wheel.zoom_by(pow(2.2, trig * delta))

func _on_tree_requested(place_spell_id: String) -> void:
	if is_open():
		if not place_spell_id.is_empty():
			_enter_place_mode(place_spell_id)
		return
	open(place_spell_id)

func _on_spell_needs_slot(spell_id: String) -> void:
	if is_open():
		_enter_place_mode(spell_id)
	else:
		open(spell_id)

func _on_perks_changed() -> void:
	if is_open():
		_refresh()

func _on_loadout_changed() -> void:
	if is_open():
		_refresh_loadout()

func _unhandled_input(event: InputEvent) -> void:
	if _menu:
		return  # atalhos e Esc ficam com o menu
	if event.is_action_pressed("toggle_perks"):
		if visible:
			close()
			get_viewport().set_input_as_handled()
		elif not UIPause.is_blocked(self):
			open()
			get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if not tab_cancel(event):
			close()
		get_viewport().set_input_as_handled()
		return
	if tab_input(event):
		get_viewport().set_input_as_handled()

# --- Talentos -----------------------------------------------------------------

## Ícone: o do nó, o da magia (técnica), o do 1º efeito com ícone ou o da skill.
func node_icon(perk_id: String) -> Texture2D:
	var def := PerkSystem.get_perk(perk_id)
	if def.type == "active":
		return SpriteLookup.for_spell(def.spell)
	var refs: Array = [String(def.get("icon", ""))]
	for key: String in def.get("effects", {}):
		refs.append(String(EFFECT_ICONS.get(key, "")))
	for ref: String in refs:
		var parts := ref.split(":")
		if parts.size() < 2:
			continue
		var tex := SpriteLookup.for_item(parts[1]) if parts[0] == "item" else SpriteLookup.for_spell(parts[1])
		if tex:
			return tex
	var skill := String(def.get("skill", ""))
	return SkillUI.icon(skill) if SkillUI.is_skill(skill) else null

func node_state(perk_id: String) -> String:
	return _wheel.state_of(perk_id)

func selected() -> String:
	return _wheel.selected

func select_node(perk_id: String) -> void:
	if PerkSystem.has_perk(perk_id):
		_wheel.select(perk_id)
		_wheel.reveal(perk_id)

## Bate com a busca (nome, trecho ou texto) e com o filtro?
func node_matches(perk_id: String) -> bool:
	var def := PerkSystem.get_perk(perk_id)
	if not _filter_skill.is_empty() and def.get("skill", "") != _filter_skill:
		return false
	var hay := " ".join([def.name, def.area, def.get("description", ""), PerkSystem.describe_effects(def.get("effects", {})),
		" ".join(def.get("traits", []))])
	return _search.is_empty() or hay.to_lower().contains(_search.to_lower())

func set_filter_skill(skill_id: String) -> void:
	_filter_skill = skill_id if SkillUI.is_skill(skill_id) else ""
	_filter_opt.select(0 if _filter_skill.is_empty() else SkillUI.SKILL_IDS.find(_filter_skill) + 1)
	_apply_filters()

func set_search(text: String) -> void:
	if _search_edit.text != text:
		_search_edit.text = text
	_search = text.strip_edges()
	_apply_filters()

func cycle_filter(dir: int) -> void:
	var idx := posmod(_filter_opt.selected + dir, _filter_opt.item_count)
	set_filter_skill("" if idx == 0 else SkillUI.SKILL_IDS[idx - 1])

func _apply_filters() -> void:
	_wheel.searching = not (_filter_skill.is_empty() and _search.is_empty())
	_wheel.matches.clear()
	if _wheel.searching:
		for id: String in PerkSystem.get_nodes():
			if node_matches(id):
				_wheel.matches[id] = true
	_wheel.refresh()
	_refresh_head()
	# Leva a vista ao achado mais perto, sem mexer na seleção.
	if _wheel.searching and not _wheel.matches.is_empty():
		_wheel.reveal(_wheel.nearest(_wheel.matches.keys(), _wheel.selected))

## Enter na busca: um achado por vez, na ordem da roda.
func _jump_to_next_match() -> void:
	var found := _wheel.matches.keys()
	if not found.is_empty():
		var at := found.find(_wheel.selected)
		select_node(found[(at + 1) % found.size()] if at >= 0 else _wheel.nearest(found, _wheel.selected))

func _go_to(index: int) -> void:
	_goto_opt.select(0)
	var target := "heart"
	if index == 1:
		target = PerkSystem.start_of(PerkSystem.origin)
	elif index > 2:
		target = PerkSystem.start_of(String(PerkSystem.all_class_ids()[index - 3]))
	_wheel.select(target)
	_wheel.center_on(target)
	_wheel.grab_focus()

# --- Montagem ----------------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	_root = panel
	var margin := MarginContainer.new()
	margin.name = "TalentsTab"
	margin.custom_minimum_size = STANDALONE_SIZE
	panel.add_child(margin)
	_content = margin
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	# Topo: título · busca · filtro · pontos · resetar
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = Lang.t("Talentos")
	header.add_child(title)
	_search_edit = LineEdit.new()
	_search_edit.name = "Search"
	_search_edit.placeholder_text = Lang.t("Buscar talento ( / )")
	_search_edit.clear_button_enabled = true
	_search_edit.custom_minimum_size = Vector2(210, 36)
	_search_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_search_edit.text_changed.connect(func(t: String): set_search(t))
	_search_edit.text_submitted.connect(func(_t): _jump_to_next_match())
	# Esc/B dentro da busca: volta para a roda (sem fechar o menu).
	_search_edit.gui_input.connect(func(ev: InputEvent):
		if ev.is_action_pressed("ui_cancel"):
			_search_edit.accept_event()
			_wheel.grab_focus())
	header.add_child(_search_edit)
	_filter_opt = OptionButton.new()
	_filter_opt.name = "SkillFilter"
	_filter_opt.custom_minimum_size = Vector2(200, 36)
	_filter_opt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_filter_opt.add_item("")
	InputHints.bind(_filter_opt, func() -> void: _filter_opt.set_item_text(0, InputHints.adapt(Lang.t("Todas as skills (Y / F)"))))
	for id in SkillUI.SKILL_IDS:
		_filter_opt.add_icon_item(SkillUI.icon(id), SkillUI.skill_name(id))
	_filter_opt.item_selected.connect(func(i: int): set_filter_skill("" if i == 0 else SkillUI.SKILL_IDS[i - 1]))
	header.add_child(_filter_opt)
	_goto_opt = OptionButton.new()
	_goto_opt.name = "GoTo"
	_goto_opt.custom_minimum_size = Vector2(150, 36)
	_goto_opt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for text: String in [Lang.t("Ir para…"), Lang.t("Minha origem"), Lang.t("Centro da roda")]:
		_goto_opt.add_item(text)
	for id: String in PerkSystem.all_class_ids():
		_goto_opt.add_item(SkillUI.branch_name(id, {}))
	_goto_opt.item_selected.connect(_go_to)
	header.add_child(_goto_opt)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_points_label = Label.new()
	_points_label.name = "Points"
	_points_label.theme_type_variation = &"HeaderLabel"
	_points_label.add_theme_font_size_override("font_size", 24)
	_points_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_points_label)
	_reset_button = Button.new()
	_reset_button.name = "Reset"
	_reset_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reset_button.pressed.connect(_on_reset_pressed)
	_reset_button.focus_exited.connect(func():
		_reset_armed = false
		_refresh_reset())
	header.add_child(_reset_button)

	# Corpo: roda | detalhes
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(body)

	_build_wheel(body)
	_build_details(body)

	_hint_label = Label.new()
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint_label.clip_text = true
	_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint_label.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_hint_label)

	# v10: blocos quadrados (ícone + nome + tecla) numa faixa só:
	# [Ataque padrão] | [Barra: 5 slots] | [Fora da barra (rola)] [Fechar].
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	vbox.add_child(bar)
	# v8 (Agente K): ataque padrão (clique / RT) — abre o AttackPicker.
	_primary_button = _make_tile("Primary")
	_primary_button.pressed.connect(func():
		var picker := get_tree().get_first_node_in_group("attack_picker")
		if picker:
			picker.open_picker())
	bar.add_child(_tile_section(Lang.t("Ataque padrão"), _primary_button))
	bar.add_child(VSeparator.new())
	# O que o golpe padrão faz depois da esquiva perfeita.
	_counter_button = _make_tile("CounterTile")
	_counter_button.pressed.connect(func():
		var picker := get_tree().get_first_node_in_group("attack_picker")
		if picker:
			picker.open_picker(true))
	bar.add_child(_tile_section(Lang.t("Contragolpe"), _counter_button))
	# O que as invocações fazem: só aparece para quem sabe invocar.
	_orders_button = _make_tile("OrdersTile")
	_orders_button.pressed.connect(func():
		var picker := get_tree().get_first_node_in_group("attack_picker")
		if picker:
			picker.open_orders())
	_orders_section = _tile_section(Lang.t("Invocações"), _orders_button)
	bar.add_child(_orders_section)
	bar.add_child(VSeparator.new())
	_slots_row = HBoxContainer.new()
	_slots_row.add_theme_constant_override("separation", 4)
	for i in SpellCaster.MAX_SLOTS:
		var b := _make_tile("Slot%d" % (i + 1))
		b.pressed.connect(_on_slot_pressed.bind(i))
		_slots_row.add_child(b)
	bar.add_child(_tile_section(Lang.t("Barra (atalhos)"), _slots_row))
	bar.add_child(VSeparator.new())
	var extra_scroll := ScrollContainer.new()
	extra_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	extra_scroll.follow_focus = true
	extra_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra_scroll.custom_minimum_size = Vector2(TILE_SIZE.x + 8, TILE_SIZE.y + 10)
	_extra_row = HBoxContainer.new()
	_extra_row.add_theme_constant_override("separation", 4)
	extra_scroll.add_child(_extra_row)
	var extra := _tile_section(Lang.t("Fora da barra — clique para equipar"), extra_scroll)
	extra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(extra)
	_close_button = Button.new()
	InputHints.bind(_close_button, func() -> void: _close_button.text = InputHints.adapt(Lang.t("Fechar (P / Esc)")))
	_close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_button.pressed.connect(close)
	bar.add_child(_close_button)
	InputHints.device().changed.connect(func() -> void:
		if _primary_button.is_visible_in_tree():
			_refresh_loadout())

## A roda e, por cima dela, a faixa com o trecho e o próximo anel.
func _build_wheel(body: Control) -> void:
	_wheel = SkillWheel.new()
	_wheel.name = "Wheel"
	_wheel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wheel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for id: String in PerkSystem.get_nodes():
		_wheel.icons[id] = node_icon(id)
	_wheel.shown_changed.connect(func(_id: String): _refresh_details())
	_wheel.pressed.connect(_on_node_pressed)
	body.add_child(_wheel)
	var strip := PanelContainer.new()
	strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(0.06, 0.045, 0.035, 0.88)
	dark.set_content_margin_all(6)
	dark.content_margin_left = 12
	dark.content_margin_right = 12
	strip.add_theme_stylebox_override("panel", dark)
	_wheel.add_child(strip)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(row)
	_area_label = _strip_label(row, 24, Color("efe3c8"))
	_ring_label = _strip_label(row, 18, RUNE_GOLD)
	_ring_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _strip_label(row: Control, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return l

## Painel de detalhes do talento mostrado.
func _build_details(body: Control) -> void:
	var details := PanelContainer.new()
	details.theme_type_variation = &"InsetPanel"
	details.custom_minimum_size = Vector2(DETAILS_W, 0)
	body.add_child(details)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 4)
	details.add_child(dv)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	dv.add_child(head)
	_detail_icon = Control.new()
	_detail_icon.custom_minimum_size = Vector2(60, 60)
	_detail_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_icon.draw.connect(_draw_detail_icon)
	head.add_child(_detail_icon)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", -2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(hv)
	_detail_name = Label.new()
	_detail_name.theme_type_variation = &"HeaderLabel"
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_name.custom_minimum_size = Vector2(DETAILS_W - 90, 0)
	_detail_name.add_theme_font_size_override("font_size", 22)
	hv.add_child(_detail_name)
	_detail_kind = Label.new()
	_detail_kind.theme_type_variation = &"MutedLabel"
	_detail_kind.add_theme_font_size_override("font_size", 16)
	_detail_kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_kind.custom_minimum_size = Vector2(DETAILS_W - 90, 0)
	hv.add_child(_detail_kind)
	_detail_pips = Control.new()
	_detail_pips.name = "RankPips"
	_detail_pips.custom_minimum_size = Vector2(0, 20)
	_detail_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_pips.draw.connect(_draw_detail_pips)
	dv.add_child(_detail_pips)
	_detail_body = RichTextLabel.new()
	_detail_body.bbcode_enabled = true
	_detail_body.scroll_active = true
	_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_body.focus_mode = Control.FOCUS_NONE
	_detail_body.custom_minimum_size = Vector2(DETAILS_W - 30, 100)
	_detail_body.add_theme_font_size_override("normal_font_size", 18)
	_detail_body.add_theme_font_size_override("bold_font_size", 18)
	_detail_body.add_theme_constant_override("line_separation", -2)
	dv.add_child(_detail_body)
	_buy_button = Button.new()
	_buy_button.name = "Buy"
	_buy_button.text = Lang.t("Comprar")
	_buy_button.clip_text = true
	_buy_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_buy_button.pressed.connect(_on_buy_pressed)
	dv.add_child(_buy_button)
	_place_button = Button.new()
	_place_button.name = "Place"
	_place_button.text = Lang.t("Colocar na barra")
	_place_button.pressed.connect(_on_place_pressed)
	dv.add_child(_place_button)

func _draw_detail_icon() -> void:
	var id := _wheel.shown()
	if PerkSystem.has_perk(id):
		var at := Vector2(PerkSystem.get_perk(id).pos[0], PerkSystem.get_perk(id).pos[1])
		SkillWheel.draw_node(_detail_icon, PerkSystem.kind(id), _wheel.state_of(id), Vector2(30, 30), 24.0,
			SkillWheel.tint(at, PerkSystem.ring_of(id)), _wheel.icons.get(id))

func _draw_detail_pips() -> void:
	var c := _detail_pips
	var id := _wheel.shown()
	if not PerkSystem.has_perk(id):
		return
	var font := c.get_theme_font("font")
	var rank := PerkSystem.get_rank(id)
	var mx := PerkSystem.max_rank(id)
	var txt := "Rank %d/%d" % [rank, mx]
	c.draw_string(font, Vector2(0, 16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK_GOLD if rank > 0 else INK_MUTED)
	var x0 := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 12.0 if font else 80.0
	for i in mx:
		var x := x0 + i * 15.0
		var pts := PackedVector2Array([Vector2(x, 4), Vector2(x + 6, 10), Vector2(x, 16), Vector2(x - 6, 10)])
		c.draw_colored_polygon(pts, Color("d99a2b") if i < rank else Color(0.35, 0.28, 0.2, 0.35))
		pts.append(pts[0])
		c.draw_polyline(pts, Color("5a3a12"), 1.0)

# --- Estado / redesenho ------------------------------------------------------

func _refresh() -> void:
	_points_label.text = Lang.t("Pontos livres: %d") % PerkSystem.points
	_points_label.add_theme_color_override("font_color", INK_GREEN if PerkSystem.points > 0 else INK_MUTED)
	_points_label.tooltip_text = Lang.t("Pontos gastos na roda: %d\nCada nível dá %d pontos de talento.") % [PerkSystem.spent_points(), PerkSystem.POINTS_PER_LEVEL]
	_points_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_wheel.refresh()
	_refresh_reset()
	_refresh_details()
	_refresh_loadout()

## Faixa do topo: trecho, achados da busca e o próximo anel.
func _refresh_head() -> void:
	_area_label.text = String(PerkSystem.get_perk(_wheel.shown()).get("area", ""))
	if _wheel.searching:
		_ring_label.text = Lang.t("%d achados") % _wheel.matches.size()
		return
	_ring_label.text = Lang.t("Todos os anéis abertos")
	for r: Dictionary in PerkSystem.rings():
		var missing := int(r.points) - PerkSystem.spent_points()
		if missing > 0:
			_ring_label.text = Lang.t("O anel %s abre com mais %s") % [r.name, _pts(missing)]
			return

func _refresh_reset() -> void:
	var cost := PerkSystem.reset_cost()
	_reset_button.disabled = PerkSystem.spent_points() == 0
	_reset_button.text = (Lang.t("Confirmar? (%d g)") if _reset_armed else Lang.t("Resetar (%d g)")) % cost
	_reset_button.tooltip_text = Lang.t("Esquece todos os talentos e devolve os pontos.\nCusta %d de ouro. Aperte duas vezes para confirmar.") % cost

## Antes do primeiro ponto, qualquer origem serve.
func _can_be_born(perk_id: String) -> bool:
	return PerkSystem.kind(perk_id) == "start" and PerkSystem.get_rank(perk_id) == 0 and PerkSystem.spent_points() == 0

func _refresh_details() -> void:
	_refresh_head()
	_detail_pips.queue_redraw()
	_detail_icon.queue_redraw()
	var id := _wheel.shown()
	if not PerkSystem.has_perk(id):
		return
	_detail_name.text = String(PerkSystem.get_perk(id).name)
	_detail_kind.text = "%s · %s" % [KIND_NAMES[PerkSystem.kind(id)], PerkSystem.ring_def(PerkSystem.ring_of(id)).name]
	_detail_pips.visible = PerkSystem.max_rank(id) > 1
	_detail_body.text = _describe(id)
	var reason := PerkSystem.buy_block_reason(id)
	var path := PerkSystem.path_to(id)
	_buy_button.text = Lang.t("Comprar (%d pt)") % PerkSystem.perk_cost(id)
	if _can_be_born(id):
		reason = ""
		_buy_button.text = Lang.t("Nascer aqui")
	elif not reason.is_empty() and path.size() > 1:
		reason = PerkSystem.path_block_reason(id)
		_buy_button.text = Lang.t("Comprar caminho (%d pt)") % PerkSystem.path_cost(id)
	_buy_button.disabled = not reason.is_empty()
	if _buy_button.disabled:
		_buy_button.text = _short_reason(id, reason)
	_buy_button.tooltip_text = reason if _buy_button.disabled else _buy_button.text
	var sid := _spell_of(id)
	_place_button.visible = not sid.is_empty() and PerkSystem.get_rank(id) > 0
	var caster := _caster()
	_place_button.text = Lang.t("Na barra (trocar slot)") if caster and caster.knows_spell(sid) else Lang.t("Colocar na barra")

## Motivo de bloqueio curto (cabe no botão); o completo fica no detalhe.
func _short_reason(perk_id: String, reason: String) -> String:
	if PerkSystem.get_rank(perk_id) >= PerkSystem.max_rank(perk_id):
		return Lang.t("Já é seu")
	if PerkSystem.kind(perk_id) == "start":
		return Lang.t("Pede a Segunda Origem")
	if PerkSystem.ring_points_missing(perk_id) > 0:
		return Lang.t("Anel fechado (faltam %s)") % _pts(PerkSystem.ring_points_missing(perk_id))
	return reason

func _spell_of(perk_id: String) -> String:
	var def := PerkSystem.get_perk(perk_id)
	if String(def.get("type", "")) != "active":
		return ""
	var sid := String(def.get("spell", ""))
	return sid if SpellDB.has_spell(sid) else ""

static func _pts(n: int) -> String:
	return "%d pt" % n if absi(n) == 1 else "%d pts" % n

static func _num(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	if v < 3.0:
		return ("%.2f" % v).replace(".", ",")
	return ("%.1f" % v).replace(".", ",")

## Efeito de uma técnica num rank: poder, recarga, duração e área, já com as
## passivas compradas.
func _active_rank_text(perk_id: String, sp: Dictionary, rank: int) -> String:
	var rm := PerkSystem.rank_mods_for(perk_id, rank)
	var parts: Array[String] = [Lang.t("poder %d%%") % roundi(float(rm["power"]) * 100.0)]
	if sp.has("cooldown"):
		parts.append(Lang.t("recarga %s s") % _num(float(sp.get("cooldown", 0)) * float(rm["cooldown"])))
	if absf(float(PerkSystem.rank_scaling(perk_id).get("duration_pct", 0.0))) > 0.0001:
		parts.append(Lang.t("duração %d%%") % roundi(float(rm["duration"]) * 100.0))
	var area := PerkSystem.AreaMods.describe(PerkSystem.AreaMods.apply(PerkSystem.spell_at(perk_id, rank, sp), PerkSystem.area_factors()))
	if not area.is_empty():
		parts.append(area)
	return ", ".join(parts)

static func _ink(text: String, color: Color) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(false), text]

## Texto do painel de detalhes (BBCode).
func _describe(perk_id: String) -> String:
	var def := PerkSystem.get_perk(perk_id)
	var lines: Array[String] = []
	var rank := PerkSystem.get_rank(perk_id)
	var mx := PerkSystem.max_rank(perk_id)
	var effects: Dictionary = def.get("effects", {})
	if def.has("description"):
		lines.append(def.description)
	if def.has("price"):
		lines.append(_ink(Lang.t("[b]Preço:[/b] %s") % def.price, INK_RED))
	elif not effects.is_empty():
		lines.append(PerkSystem.describe_effects(effects))
	if def.type == "active":
		var sp := SpellDB.get_spell(def.spell)
		lines.append(Lang.t("Gasta %d de %s.") % [int(sp.get("cost", 0)), Lang.t("vigor") if sp.get("resource", "") == "stamina" else Lang.t("mana")])
		if rank > 0:
			lines.append("Rank %d: %s" % [rank, _active_rank_text(perk_id, sp, rank)])
		if rank < mx:
			lines.append(_ink(Lang.t("Próximo (rank %d): %s") % [rank + 1, _active_rank_text(perk_id, sp, rank + 1)], INK_GREEN))
		for t: String in def.get("traits", []):
			lines.append(_ink("• " + t, INK_GOLD))
	if effects.has("technique_cooldown_pct"):
		for id: String in PerkSystem.get_nodes():
			if perk_id in PerkSystem.get_perk(id).get("cooldown_perks", []):
				lines.append(_ink(Lang.t("Vale para %s. Com os %d talentos dela, a recarga some.") % [PerkSystem.get_perk(id).name, PerkSystem.get_perk(id).cooldown_perks.size()], INK_GOLD))
	var sk := String(def.get("skill", ""))
	if def.type == "active" and SkillUI.is_skill(sk):
		var st := SkillUI.player_stats(get_tree())
		var txt := Lang.t("Escala com %s") % SkillUI.skill_name(sk)
		if SkillUI.has_api(st):
			txt += Lang.t(": nível %d → %s") % [SkillUI.level(st, sk), SkillUI.fmt_mult(SkillUI.mult(st, sk))]
		lines.append(_ink(txt, INK_MUTED))
	var reason := PerkSystem.buy_block_reason(perk_id)
	var path := PerkSystem.path_to(perk_id)
	if _can_be_born(perk_id):
		lines.append(_ink(Lang.t("Você ainda não gastou pontos: pode começar por aqui."), INK_GREEN))
	elif path.size() > 1:
		lines.append(_ink(Lang.t("Caminho: %d talentos, %s.") % [path.size(), _pts(PerkSystem.path_cost(perk_id))], INK_MUTED))
		reason = PerkSystem.path_block_reason(perk_id)
	if not reason.is_empty() and rank < mx and not _can_be_born(perk_id):
		lines.append(_ink(reason, INK_RED))
	return "\n".join(lines)

# --- Blocos da barra (v10) ----------------------------------------------------

const TILE_SIZE := Vector2(80, 70)

## Título pequeno em cima de um grupo de blocos.
func _tile_section(title: String, content: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var l := Label.new()
	l.text = title
	l.theme_type_variation = &"MutedLabel"
	l.add_theme_font_size_override("font_size", 13)
	v.add_child(l)
	v.add_child(content)
	return v

## Bloco quadrado: tecla em cima, ícone no meio, nome (até 2 linhas) embaixo.
static func _make_tile(node_name: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.custom_minimum_size = TILE_SIZE
	var v := VBoxContainer.new()
	v.name = "Face"
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 3
	v.offset_right = -3
	v.offset_top = 2
	v.offset_bottom = -2
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var key := Label.new()
	key.name = "Key"
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_theme_font_size_override("font_size", 12)
	key.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45))
	key.add_theme_constant_override("outline_size", 3)
	key.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	key.clip_text = true
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(key)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(icon)
	var nm := Label.new()
	nm.name = "Name"
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.max_lines_visible = 2
	nm.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nm.add_theme_font_size_override("font_size", 11)
	nm.add_theme_constant_override("line_spacing", -3)
	nm.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	nm.add_theme_constant_override("outline_size", 3)
	nm.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.9))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nm)
	return b

static func _set_tile(b: Button, key_text: String, spell_id: String, label: String) -> void:
	(b.get_node("Face/Key") as Label).text = key_text
	(b.get_node("Face/Icon") as TextureRect).texture = SpriteLookup.for_spell(spell_id) if not spell_id.is_empty() else null
	(b.get_node("Face/Name") as Label).text = label


func _refresh_loadout() -> void:
	var caster := _caster()
	if caster == null:
		return
	var prim := caster.get_primary()
	var prim_name := String(SpellDB.get_spell(prim).get("name", prim))
	_set_tile(_primary_button, InputHints.hint("attack"), prim, prim_name)
	_primary_button.tooltip_text = Lang.t("Ataque: %s\nAtaque padrão (%s). Aperte para trocar.") % [prim_name, InputHints.hint("attack")]
	var counter := caster.get_counter()
	var counter_name := prim_name if counter.is_empty() else String(SpellDB.get_spell(counter).get("name", counter))
	_set_tile(_counter_button, Lang.t("pós-esquiva"), prim if counter.is_empty() else counter, counter_name)
	_counter_button.tooltip_text = Lang.t("Contragolpe: %s\nÉ o que o ataque padrão corpo a corpo solta depois de uma esquiva perfeita. Aperte para trocar.") % counter_name
	_orders_section.visible = caster.has_summons()
	var order: String = AttackPickerScript.order_name(Summon.order)
	_set_tile(_orders_button, Lang.t("aliados"), "raise_skeleton", order)
	_orders_button.tooltip_text = Lang.t("Invocações: %s\nEscolha se os aliados batem com força total ou se protegem você. Aperte para trocar.") % order
	for i in _slots_row.get_child_count():
		var b: Button = _slots_row.get_child(i)
		b.visible = i < caster.open_slots()
		var sid := caster.get_spell_id(i)
		var nm := "—" if sid.is_empty() else String(SpellDB.get_spell(sid).get("name", sid))
		var keys := InputHints.hint("cast_%d" % (i + 1))
		# v12: magia de arco sem arco fica guardada no slot, mas some da barra.
		var hidden := not sid.is_empty() and not caster.is_spell_available(sid)
		_set_tile(b, keys, "" if hidden else sid, "—" if hidden else nm)
		b.tooltip_text = "Slot %d (%s): %s" % [i + 1, keys, nm]
		var srank := PerkSystem.spell_rank(sid) if not sid.is_empty() else 0
		if srank > 0:
			b.tooltip_text += " (rank %d)" % srank
		if hidden:
			b.tooltip_text = Lang.t("Slot %d (%s): — (magia guardada: %s; %s)") % [i + 1, keys, nm, caster.weapon_block_reason(sid).to_lower()]
		if not _place_spell.is_empty():
			b.modulate = COLOR_AVAILABLE
		elif i == _swap_from:
			b.modulate = COLOR_MAXED
		else:
			b.modulate = Color.WHITE
	for child in _extra_row.get_children():
		_extra_row.remove_child(child)
		child.queue_free()
	var off_bar: Array[String] = []
	for sid in PerkSystem.known_spells():
		# v12: as que exigem arma ausente (arco) não aparecem.
		if not caster.knows_spell(sid) and caster.is_spell_available(sid):
			off_bar.append(sid)
	if off_bar.is_empty():
		var l := Label.new()
		l.text = Lang.t("— (tudo equipado)")
		l.theme_type_variation = &"MutedLabel"
		_extra_row.add_child(l)
	for sid in off_bar:
		var nm := String(SpellDB.get_spell(sid).get("name", sid))
		var b := _make_tile("Extra_" + sid)
		_set_tile(b, Lang.t("+ equipar"), sid, nm)
		b.tooltip_text = Lang.t("%s — clique e depois escolha o slot da barra.") % nm
		if sid == _place_spell:
			b.modulate = COLOR_AVAILABLE
		b.pressed.connect(_enter_place_mode.bind(sid))
		_extra_row.add_child(b)
	if not _place_spell.is_empty():
		_hint_label.text = InputHints.adapt(Lang.t("Escolha o slot da barra para %s (substitui a magia que estiver lá). B/Esc cancela.")) % String(SpellDB.get_spell(_place_spell).get("name", _place_spell))
		_hint_label.add_theme_color_override("font_color", INK_GREEN)
	elif _swap_from >= 0:
		_hint_label.text = Lang.t("Escolha outro slot para trocar com o slot %d.") % (_swap_from + 1)
		_hint_label.add_theme_color_override("font_color", INK_GOLD)
	else:
		_hint_label.text = InputHints.pick(Lang.t("Clique compra · Arraste para mover · Zoom com a roda do mouse ou +/- · / busca · F filtro"),
			Lang.t("A compra · Analógico dir. move · Zoom com LT/RT · L3 visão geral · B sai da roda · Y filtro"))
		_hint_label.add_theme_color_override("font_color", INK_MUTED)

func _enter_place_mode(spell_id: String) -> void:
	var caster := _caster()
	if caster and not caster.is_spell_available(spell_id):
		EventBus.toast_requested.emit(caster.weapon_block_reason(spell_id))
		return
	_place_spell = spell_id
	_swap_from = -1
	_refresh_loadout()
	UIFocus.focus_first(_slots_row)

# --- Ações -------------------------------------------------------------------

## Clique / A no talento: compra se der; técnica comprada fora da barra →
## escolher espaço; longe → vai ao botão do caminho; senão mostra o motivo.
func _on_node_pressed(perk_id: String) -> void:
	if PerkSystem.can_buy(perk_id):
		buy_selected()
		return
	var sid := _spell_of(perk_id)
	var caster := _caster()
	if not sid.is_empty() and PerkSystem.get_rank(perk_id) > 0 and caster and not caster.knows_spell(sid):
		_enter_place_mode(sid)
	elif not _buy_button.disabled:
		_buy_button.grab_focus()
	elif PerkSystem.get_rank(perk_id) < PerkSystem.max_rank(perk_id):
		EventBus.toast_requested.emit(PerkSystem.buy_block_reason(perk_id) if PerkSystem.path_to(perk_id).size() < 2 else PerkSystem.path_block_reason(perk_id))

## Compra o talento selecionado, ou o caminho até ele (true se comprou).
func buy_selected() -> bool:
	var id := _wheel.selected
	var done := false
	if _can_be_born(id):
		done = PerkSystem.set_origin(PerkSystem.get_perk(id).origins[0])
	elif PerkSystem.can_buy(id):
		done = PerkSystem.buy(id)
	else:
		done = PerkSystem.buy_path(id)
	# Sem modo de colocação, o foco volta para a roda.
	if done and _place_spell.is_empty():
		_wheel.grab_focus()
	return done

func _on_buy_pressed() -> void:
	buy_selected()

func _on_place_pressed() -> void:
	var sid := _spell_of(_wheel.selected)
	if not sid.is_empty():
		_enter_place_mode(sid)

func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		_refresh_reset()
		return
	_reset_armed = false
	PerkSystem.reset_with_gold()
	_refresh()

func _on_slot_pressed(slot: int) -> void:
	var caster := _caster()
	if caster == null:
		return
	if not _place_spell.is_empty():
		caster.set_slot(slot, _place_spell)
		var nm := String(SpellDB.get_spell(_place_spell).get("name", _place_spell))
		EventBus.toast_requested.emit(Lang.t("%s no slot %d.") % [nm, slot + 1])
		_place_spell = ""
		_refresh_loadout()
		_refresh_details()
		return
	if _swap_from < 0:
		_swap_from = slot
	elif _swap_from == slot:
		_swap_from = -1
	else:
		caster.swap_slots(_swap_from, slot)
		_swap_from = -1
	_refresh_loadout()

func _caster() -> SpellCaster:
	var player := get_tree().get_first_node_in_group("player")
	return player.get_node_or_null("SpellCaster") as SpellCaster if player else null
