extends CanvasLayer
## Tela de morte: quem derrubou o jogador, os últimos golpes, onde e quando
## foi e o que ele fez desde o último renascimento. Um botão só: reviver no
## assentamento conhecido mais próximo (scripts/world/respawn.gd).
##
## Criada pelo player (`_spawn_ui`), grupo "death_screen". `open()` pausa o
## jogo, mostra a queda por um instante e então a página. Testes:
## `get_first_node_in_group("death_screen").revive()` renasce na hora.
##
## Enquanto o jogador vive, guarda os últimos golpes recebidos (o valor real,
## depois da defesa, da esquiva e do escudo de mana).
##
## Carregar outra partida com a tela aberta fecha a tela e solta a pausa.

const TITLE_FONT := preload("res://assets/ui/fonts/Jacquard24-Regular.ttf")
const HITS := 5
const FALL_TIME := 1.0
const SHOW_TIME := 0.45
static var SHOTS := Lang.dict({"enemy_arrow": "Flecha", "dark_bolt": "Projétil sombrio", "fire_bolt": "Projétil de fogo", "ice_lance": "Lança de gelo"})
const INK := Color("4a2c17")
const BLOOD := Color("9c2a1c")
const GOLD := Color("ffda87")
const IVORY := Color("fff0cb")

const FADE_SHADER := "shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float k = 0.0;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	float edge = smoothstep(0.2, 0.85, distance(UV, vec2(0.5)));
	vec3 fallen = mix(c, vec3(grey) * vec3(1.0, 0.82, 0.8), 0.8) * (0.42 - 0.3 * edge);
	COLOR = vec4(mix(c, fallen, k), 1.0);
}"

## Últimos golpes, do mais antigo ao mais novo: {amount, who, level, attack}.
var hits: Array = []
## Resumo mostrado (montado no `open`).
var summary: Dictionary = {}
var button: Button

var _stats: Stats
var _hp := 0
var _pending := {}
var _shade := ColorRect.new()
var _page := CenterContainer.new()
var _tween: Tween
var _busy := false

func _ready() -> void:
	add_to_group("death_screen")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 70
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = FADE_SHADER
	_shade.material = material
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_page)
	hide()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		_stats = player.get_node("Stats")
		_hp = _stats.hp
		_stats.damaged.connect(_on_damaged)
		_stats.hp_changed.connect(_on_hp_changed)
	EventBus.game_loaded.connect(_forget_hits)

func _exit_tree() -> void:
	if visible:
		hide()
		UIPause.release(self)

func is_open() -> bool:
	return visible

# ------------------------------------------------------------------ golpes

func _forget_hits() -> void:
	hits.clear()

func _on_damaged(amount: int, source: Node) -> void:
	_pending = {"amount": amount, "who": "", "level": 0, "attack": ""}
	if not is_instance_valid(source):
		return
	if source.get("enemy_id") != null:
		_pending.who = String(MobDB.get_mob(source.enemy_id).get("name", source.enemy_id))
		_pending.level = source.level
		var fx := String(source._ranged.get("fx", "enemy_arrow")) if not source._ranged.is_empty() else ""
		_pending.attack = Lang.t("Golpe corpo a corpo") if fx.is_empty() else SHOTS.get(fx, Lang.t("Projétil"))

## O Stats avisa `damaged` e, logo depois, a vida que sobrou: a diferença é o
## que o golpe tirou de fato.
func _on_hp_changed(cur: int, _max: int) -> void:
	if not _pending.is_empty():
		var taken := _hp - cur
		# `hp` escrito direto (modo de teste) não passa pelo sinal.
		if taken <= 0 and cur == 0:
			taken = _pending.amount
		if taken > 0:
			_pending.amount = taken
			hits.append(_pending)
			if hits.size() > HITS:
				hits.pop_front()
		_pending = {}
	_hp = cur
	if visible and cur > 0:
		# Outra partida foi carregada, ou alguém curou o jogador caído.
		close()

# ------------------------------------------------------------------ abrir

func open() -> void:
	if visible:
		return
	_close_panels()
	summary = _build_summary()
	_build_page()
	_busy = true
	_page.modulate.a = 0.0
	_set_fade(0.0)
	show()
	UIPause.acquire(self)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var visual := _player_visual()
	if visual:
		visual.process_mode = Node.PROCESS_MODE_ALWAYS
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_fade, 0.0, 1.0, FALL_TIME)
	_tween.tween_property(_page, "modulate:a", 1.0, SHOW_TIME)
	# O foco só chega com a página visível: quem estava atacando não confirma
	# sem querer.
	_tween.tween_callback(_enable)

func _enable() -> void:
	_busy = false
	button.disabled = false
	button.grab_focus()

func _set_fade(k: float) -> void:
	(_shade.material as ShaderMaterial).set_shader_parameter("k", k)

func _player_visual() -> Node:
	var player := _stats.get_parent() if is_instance_valid(_stats) else null
	return player.get_node_or_null("Visual") if player else null

## Menus abertos por cima do jogo perderiam a pausa ao fechar depois.
func _close_panels() -> void:
	for n in get_parent().find_children("*", "CanvasLayer", true, false):
		if n == self or not n.visible or not UIPause.holds(n):
			continue
		for method in ["close", "_close"]:
			if n.has_method(method):
				n.call(method)
				break

func _build_summary() -> Dictionary:
	var player := _stats.get_parent() as Node2D
	var cell := Grid.cell_of(player)
	var map_id := WorldManager.current_map_id
	var map := WorldManager.get_current_map()
	var place := String(map.display_name) if map else ""
	if not (map and map.is_dungeon):
		place = String(WorldRegions.region_at(map_id, cell).get("name", place))
	var life: Dictionary = WorldManager.life
	return {
		"killer": hits.back() if _stats.hp <= 0 and not hits.is_empty() else {},
		"place": place,
		"time": Lang.t("%s do dia %d") % [GameClock.clock_text(), GameClock.day()],
		"alive": WorldManager.play_time - float(life.since),
		"xp": maxi(0, _stats.total_xp() - int(life.xp)) if int(life.xp) >= 0 else 0,
		"kills": int(life.kills),
		"dest": Respawn.nearest(map_id, cell),
	}

# ------------------------------------------------------------------ fechar

## Renasce no destino mostrado. false = a tela não está aberta.
func revive() -> bool:
	if not visible:
		return false
	var dest: Dictionary = summary.dest
	var player := _stats.get_parent() as Node2D
	close()
	Respawn.go(player, dest)
	return true

## Fecha sem renascer (outra partida carregada).
func close() -> void:
	if not visible:
		return
	if _tween:
		_tween.kill()
	_busy = false
	hits.clear()
	hide()
	var visual := _player_visual()
	if visual:
		visual.process_mode = Node.PROCESS_MODE_INHERIT
	get_viewport().gui_release_focus()
	UIPause.release(self)

func _on_revive_pressed() -> void:
	if _busy:
		return
	_busy = true
	button.disabled = true
	WorldManager.fade_through(revive)

## Só o botão fecha a tela: Esc, atalhos e cliques fora não passam adiante.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	get_viewport().set_input_as_handled()
	if not _busy and event.is_action_pressed("ui_accept") and not button.has_focus():
		button.grab_focus()

# ------------------------------------------------------------------ página

func _build_page() -> void:
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_page.add_child(box)
	var title := _text(box, Lang.t("Você caiu"), 84, GOLD)
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_constant_override("outline_size", 10)
	_text(box, _killer_line(), 28, IVORY).add_theme_constant_override("outline_size", 6)
	var panel := PanelContainer.new()
	box.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 22)
	margin.add_child(columns)
	_build_hits(_column(columns, Lang.t("Últimos golpes"), 390))
	var rule := ColorRect.new()
	rule.color = Color(0.47, 0.345, 0.196, 0.5)
	rule.custom_minimum_size.x = 2
	columns.add_child(rule)
	_build_life(_column(columns, Lang.t("Esta jornada"), 330))
	button = Button.new()
	button.text = Lang.t("Reviver em %s") % summary.dest.name
	button.custom_minimum_size = Vector2(420, 54)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 28)
	button.disabled = true
	button.pressed.connect(_on_revive_pressed)
	# As setas não têm para onde ir: o foco fica no botão.
	for side in 4:
		button.set_focus_neighbor(side, ^".")
	button.focus_next = ^"."
	button.focus_previous = ^"."
	box.add_child(button)

func _killer_line() -> String:
	var k: Dictionary = summary.killer
	if k.is_empty() or String(k.who).is_empty():
		return Lang.t("Os ferimentos venceram.")
	return Lang.t("%s, nível %d  ·  %s") % [k.who, k.level, k.attack]

func _build_hits(parent: Control) -> void:
	if hits.is_empty():
		_text(parent, Lang.t("Nenhum golpe recebido."), 20, INK, HORIZONTAL_ALIGNMENT_LEFT)
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	parent.add_child(grid)
	for i in range(hits.size() - 1, -1, -1):
		var h: Dictionary = hits[i]
		var amount := _text(grid, "−%d" % h.amount, 26, BLOOD, HORIZONTAL_ALIGNMENT_RIGHT)
		amount.custom_minimum_size.x = 58
		var who := Lang.t("%s, nível %d") % [h.who, h.level] if h.who else Lang.t("Origem desconhecida")
		var line := VBoxContainer.new()
		line.add_theme_constant_override("separation", -6)
		grid.add_child(line)
		_text(line, who, 20, INK, HORIZONTAL_ALIGNMENT_LEFT)
		if h.attack:
			_text(line, h.attack, 16, INK.lightened(0.22), HORIZONTAL_ALIGNMENT_LEFT)

func _build_life(parent: Control) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	for row in [[Lang.t("Lugar"), summary.place], [Lang.t("Hora"), summary.time], [Lang.t("De pé por"), _duration(summary.alive)],
			[Lang.t("XP ganho"), str(summary.xp)], [Lang.t("Inimigos abatidos"), str(summary.kills)]]:
		_text(grid, row[0], 20, INK.lightened(0.22), HORIZONTAL_ALIGNMENT_LEFT)
		var value := _text(grid, row[1], 20, INK, HORIZONTAL_ALIGNMENT_LEFT)
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.custom_minimum_size.x = 180

func _column(parent: Control, title: String, width: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width
	column.add_theme_constant_override("separation", 8)
	parent.add_child(column)
	var head := Label.new()
	head.text = title
	head.theme_type_variation = &"HeaderLabel"
	head.add_theme_font_size_override("font_size", 24)
	column.add_child(head)
	column.add_child(HSeparator.new())
	return column

func _text(parent: Control, value: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = value
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1c0d08"))
	parent.add_child(l)
	return l

static func _duration(seconds: float) -> String:
	var s := int(seconds)
	if s < 3600:
		return Lang.t("%d min %02d s") % [s / 60, s % 60]
	return Lang.t("%d h %02d min") % [s / 3600, s / 60 % 60]
