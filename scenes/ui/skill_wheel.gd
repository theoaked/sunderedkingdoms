extends Control
## A roda de talentos desenhada (aba Talentos, perk_tree.gd). Um controle só,
## com foco próprio: o cursor é o talento selecionado.
##
##  - mouse: passar por cima só mostra (`shown`), clicar seleciona e aperta,
##    arrastar move, a roda do mouse aproxima;
##  - setas/D-pad: vão ao talento mais próximo naquela direção, com preferência
##    pelos ligados; sem ninguém ali, o foco sai para o vizinho de foco;
##  - analógico direito move e LT/RT aproximam (perk_tree.gd repassa).
##
## Três camadas: o fundo (este nó), o mundo (`_world`, com escala: só é
## redesenhado quando algo muda) e o que segue a tela (`_over`: nomes,
## seleção e caminho).

## O talento mostrado mudou (cursor ou mouse).
signal shown_changed(perk_id: String)
## Clique, Enter ou A sobre o talento.
signal pressed(perk_id: String)

const RADIUS := {"start": 25.0, "small": 10.5, "notable": 17.0, "active": 21.0, "keystone": 22.0}
## Raio da borda externa de cada anel, do 1 ao 5.
const RING_EDGE := [1040.0, 760.0, 568.0, 368.0, 138.0]
const ZOOM_MAX := 1.9
const ZOOM_NEAR := 1.0
const ZOOM_STEP := 1.15
## Abaixo disto os ícones viram borrão: só a forma e a cor.
const ICONS_FROM := 0.5
const TOP := 46.0
const MARGIN := 90.0
const EDGE := Vector2(1130, 1130)
const NAV_REACH := 330.0
## Matiz de cada classe em volta da roda (0 a 360).
const HUES := [[1.0, 20.0], [5.0, 60.0], [9.0, 145.0], [13.0, 265.0], [17.0, 380.0]]
const GOLD := Color("f0b850")
const GREEN := Color("86d860")
const STONE_TOP := Color("2a221c")
const STONE_BOTTOM := Color("15100d")

var selected := ""
var hovered := ""
var zoom := ZOOM_NEAR
## Ícone de cada talento (perk_tree.gd preenche).
var icons: Dictionary = {}
## Talentos em destaque na busca; vazio = todos.
var matches: Dictionary = {}
var searching := false

var _states: Dictionary = {}
var _pos: Dictionary = {}
var _pan := Vector2.ZERO
var _pan_target := Vector2.ZERO
var _held := false
var _moved := 0.0
var _seen_size := Vector2.ZERO
var _world: Control
var _over: Control

func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(300, 200)

func _ready() -> void:
	_world = _layer(_draw_world)
	_world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# O motor não desenha um controle cujo retângulo saiu da tela: o do mundo
	# cobre a roda inteira, com o centro dela em EDGE.
	_world.size = EDGE * 2.0
	_over = _layer(_draw_over)
	mouse_exited.connect(_hover.bind(""))
	focus_entered.connect(_over.queue_redraw)
	focus_exited.connect(_over.queue_redraw)

func _layer(painter: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter)
	add_child(c)
	return c

## Relê ranks e pontos e redesenha.
func refresh() -> void:
	if _pos.size() != PerkSystem.get_nodes().size():
		_pos.clear()
		for id: String in PerkSystem.get_nodes():
			var p: Array = PerkSystem.get_perk(id).pos
			_pos[id] = Vector2(p[0], p[1])
	_states = PerkSystem.states()
	_world.queue_redraw()
	_over.queue_redraw()

func state_of(perk_id: String) -> String:
	return String(_states.get(perk_id, "locked"))

# --- Visão ---------------------------------------------------------------------

func fit_zoom() -> float:
	return minf(size.x, size.y - TOP) / (2.0 * (RING_EDGE[0] + MARGIN))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if size.distance_to(_seen_size) > 1.0:
		_seen_size = size
		center_on(selected, true)
	if _pan.distance_to(_pan_target) > 0.5:
		_pan = _pan.lerp(_pan_target, 1.0 - exp(-14.0 * maxf(delta, 1.0 / 120.0)))
		_apply()
	elif _pan != _pan_target:
		_pan = _pan_target
		_apply()

func _apply() -> void:
	_world.position = _pan - EDGE * zoom
	_world.scale = Vector2(zoom, zoom)
	_over.queue_redraw()

func _view_center() -> Vector2:
	return Vector2(size.x / 2.0, (size.y + TOP) / 2.0)

## O centro da tela nunca sai da roda.
func _clamped(pan: Vector2) -> Vector2:
	var off := (_view_center() - pan) / zoom
	var reach := maxf(0.0, RING_EDGE[0] + MARGIN - minf(size.x, size.y) * 0.4 / zoom)
	return _view_center() - off.limit_length(reach) * zoom

func pan_by(delta: Vector2) -> void:
	_pan_target = _clamped(_pan_target + delta)
	_pan = _pan_target
	_apply()

func zoom_by(k: float, pivot: Variant = null) -> void:
	var at: Vector2 = pivot if pivot is Vector2 else _view_center()
	var world_point := (at - _pan) / zoom
	var icons_before := zoom >= ICONS_FROM
	zoom = clampf(zoom * k, fit_zoom(), ZOOM_MAX)
	_pan_target = _clamped(at - world_point * zoom)
	_pan = _pan_target
	if icons_before != (zoom >= ICONS_FROM):
		_world.queue_redraw()
	_apply()

func set_zoom(value: float) -> void:
	zoom_by(value / zoom)

## Talento no meio da tela ("" = o centro da roda).
func center_on(perk_id: String, instant := false) -> void:
	_pan_target = _clamped(_view_center() - _pos.get(perk_id, Vector2.ZERO) * zoom)
	if instant:
		_pan = _pan_target
		_apply()

## Só anda se o talento estiver perto da borda da tela.
func reveal(perk_id: String) -> void:
	var at: Vector2 = _pan_target + _pos.get(perk_id, Vector2.ZERO) * zoom
	if not Rect2(Vector2(0, TOP), size - Vector2(0, TOP)).grow(-60.0).has_point(at):
		center_on(perk_id)

func toggle_overview() -> void:
	set_zoom(ZOOM_NEAR if zoom < ICONS_FROM else fit_zoom())
	center_on(selected if zoom >= ICONS_FROM else "", true)

## Posição do talento na tela, já com o movimento terminado.
func screen_pos(perk_id: String) -> Vector2:
	return _pan_target + _pos.get(perk_id, Vector2.ZERO) * zoom

func node_at(point: Vector2) -> String:
	var at := (point - _pan) / zoom
	var best := ""
	# Longe, a área de toque não encolhe junto com o desenho.
	var best_d := 8.0 / zoom
	for id: String in _pos:
		var d: float = at.distance_to(_pos[id]) - float(RADIUS[PerkSystem.kind(id)])
		if d < best_d:
			best = id
			best_d = d
	return best

# --- Seleção e entrada -----------------------------------------------------------

## O que os detalhes mostram: o que está sob o mouse ou o selecionado.
func shown() -> String:
	return selected if hovered.is_empty() else hovered

func select(perk_id: String) -> void:
	selected = perk_id
	hovered = ""
	_over.queue_redraw()
	shown_changed.emit(perk_id)

func _hover(perk_id: String) -> void:
	if perk_id != hovered:
		hovered = perk_id
		_over.queue_redraw()
		shown_changed.emit(shown())

## Dos talentos dados, o mais perto de `perk_id`.
func nearest(ids: Array, perk_id: String) -> String:
	var from: Vector2 = _pos.get(perk_id, Vector2.ZERO)
	return ids.reduce(func(a: String, b: String) -> String: return a if from.distance_to(_pos[a]) <= from.distance_to(_pos[b]) else b)

## Talento mais próximo na direção `dir` ("" se não há).
func next_in(dir: Vector2) -> String:
	if not _pos.has(selected):
		return PerkSystem.start_of(PerkSystem.origin)
	var from: Vector2 = _pos[selected]
	var linked := PerkSystem.neighbors(selected)
	var best := ""
	var best_score := INF
	for id: String in _pos:
		if id == selected:
			continue
		var to: Vector2 = _pos[id] - from
		var dist := to.length()
		var turn := absf(dir.angle_to(to))
		if dist > NAV_REACH or turn > deg_to_rad(62):
			continue
		var score := dist * (1.0 + turn * turn * 1.6) * (0.75 if id in linked else 1.0)
		if score < best_score:
			best = id
			best_score = score
	return best

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		_on_mouse_button(ev)
	elif ev is InputEventMouseMotion:
		if _held:
			if ev.button_mask == 0:
				_held = false
				return
			_moved += ev.relative.length()
			if _moved > 6.0:
				pan_by(ev.relative)
			accept_event()
		else:
			var under := node_at(ev.position)
			mouse_default_cursor_shape = Control.CURSOR_ARROW if under.is_empty() else Control.CURSOR_POINTING_HAND
			_hover(under)
	elif ev.is_action_pressed("ui_accept"):
		accept_event()
		if not selected.is_empty():
			pressed.emit(selected)
	else:
		for step: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
			# O analógico manda vários eventos enquanto inclina: só o primeiro conta.
			if not ev.is_action_pressed(step[0], true) or (ev is InputEventJoypadMotion and not Input.is_action_just_pressed(step[0])):
				continue
			var to := next_in(step[1])
			if not to.is_empty():
				accept_event()
				select(to)
				reveal(to)
			return

func _on_mouse_button(ev: InputEventMouseButton) -> void:
	if ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if ev.pressed:
			zoom_by(ZOOM_STEP if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP, ev.position)
		accept_event()
		return
	accept_event()
	if ev.pressed:
		_held = true
		_moved = 0.0
		return
	var clicked := _held and _moved <= 6.0 and ev.button_index == MOUSE_BUTTON_LEFT
	_held = false
	var under := node_at(ev.position)
	if clicked and not under.is_empty():
		select(under)
		pressed.emit(under)

func release_drag() -> void:
	_held = false

# --- Desenho ---------------------------------------------------------------------

## Cor da classe; perto do centro ela some e vira o dourado comum.
static func tint(at: Vector2, ring: int) -> Color:
	if ring == 5:
		return Color("e8c46a")
	var turn := fposmod(rad_to_deg(at.angle()) / 22.5 + 4.0, 16.0)
	if turn < 1.0:
		turn += 16.0
	var hue := 0.0
	for i in range(1, HUES.size()):
		if turn <= HUES[i][0]:
			hue = remap(turn, HUES[i - 1][0], HUES[i][0], HUES[i - 1][1], HUES[i][1])
			break
	return Color.from_ok_hsl(fposmod(hue / 360.0, 1.0), [0.0, 0.62, 0.5, 0.38, 0.3][ring], 0.66)

static func shape(kind: String, c: Vector2, r: float) -> PackedVector2Array:
	var sides: int = {"active": 6, "keystone": 4, "start": 8}.get(kind, 20 if kind == "notable" else 12)
	var pts := PackedVector2Array()
	for i in sides:
		pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * i / sides) * r)
	return pts

## Um talento em `ci`. Serve à roda e ao painel de detalhes.
static func draw_node(ci: CanvasItem, kind: String, state: String, c: Vector2, r: float, color: Color, icon: Texture2D) -> void:
	var owned := state == "maxed" or state == "partial"
	var frame := color.darkened(0.35)
	var fill := Color("211b17").lerp(color, 0.10)
	match state:
		"maxed", "partial":
			frame = GOLD
			fill = Color("3a2c18").lerp(color, 0.30)
		"available":
			frame = GREEN
			fill = Color("22301c")
		"unlocked":
			frame = color
	if owned or state == "available":
		ci.draw_circle(c, r + 6.0, Color(frame, 0.16))
	ci.draw_colored_polygon(shape(kind, c, r + 1.5), Color("0b0907"))
	ci.draw_colored_polygon(shape(kind, c, r), frame)
	ci.draw_colored_polygon(shape(kind, c, r - (2.0 if kind == "small" else 3.0)), fill)
	if kind == "keystone":
		var inner := shape(kind, c, r - 6.0)
		inner.append(inner[0])
		ci.draw_polyline(inner, Color(frame, 0.7), 1.0)
	if icon:
		var side: float = r * {"active": 1.35, "notable": 1.3, "small": 1.35, "keystone": 1.1, "start": 1.4}[kind]
		var shade := Color.WHITE if owned or state == "available" else Color(0.72, 0.70, 0.68) if state == "unlocked" else Color(0.62, 0.60, 0.60)
		ci.draw_texture_rect(icon, Rect2(c - Vector2(side, side) / 2.0, Vector2(side, side)), false, shade)
	elif kind != "small" or owned:
		ci.draw_circle(c, r * 0.4, frame if owned else color.darkened(0.2))

func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([STONE_TOP, STONE_TOP, STONE_BOTTOM, STONE_BOTTOM]))

func _draw_world() -> void:
	_world.draw_set_transform(EDGE)
	var spent := PerkSystem.spent_points()
	for i in RING_EDGE.size():
		var closed: bool = spent < int(PerkSystem.ring_def(i + 1).points)
		_world.draw_circle(Vector2.ZERO, RING_EDGE[i], Color(0, 0, 0, 0.16) if closed else Color(1.0, 0.85, 0.6, 0.022))
		_world.draw_arc(Vector2.ZERO, RING_EDGE[i], 0, TAU, 160, Color(GOLD, 0.10 if closed else 0.28), 2.0)
	for pair: Array in PerkSystem.links():
		var a := PerkSystem.get_rank(pair[0]) > 0
		var b := PerkSystem.get_rank(pair[1]) > 0
		var color := GOLD if a and b else Color(GREEN, 0.75) if state_of(pair[0]) == "available" and b or state_of(pair[1]) == "available" and a else Color(0.45, 0.39, 0.33, 0.7)
		if searching:
			color.a *= 0.35
		_world.draw_line(_pos[pair[0]], _pos[pair[1]], color, 4.0 if a and b else 2.0)
	var close := zoom >= ICONS_FROM
	for id: String in _pos:
		var kind := PerkSystem.kind(id)
		var at: Vector2 = _pos[id]
		var r: float = RADIUS[kind] * (1.0 if close else 1.35)
		var color := tint(at, PerkSystem.ring_of(id))
		var found := searching and matches.has(id)
		if close:
			draw_node(_world, kind, state_of(id), at, r, color, icons.get(id))
		else:
			var dot: Color = {"maxed": GOLD, "partial": GOLD, "available": GREEN}.get(state_of(id), color.darkened(0.15))
			_world.draw_colored_polygon(shape(kind, at, r + 4.0), Color("0b0907"))
			_world.draw_colored_polygon(shape(kind, at, r), dot)
		if searching and not found:
			_world.draw_circle(at, r + 2.0, Color(0.09, 0.07, 0.06, 0.72))
		elif found:
			_world.draw_arc(at, r + 7.0, 0, TAU, 32, Color("fff0b8"), 3.0 if close else 7.0)
		var top := PerkSystem.max_rank(id)
		if top > 1 and close:
			for k in top:
				var pip := at + Vector2((k - (top - 1) / 2.0) * 7.0, r + 5.0)
				_world.draw_circle(pip, 3.2, Color("0b0907"))
				_world.draw_circle(pip, 2.2, GOLD if k < PerkSystem.get_rank(id) else Color("5a5048"))

func _draw_over() -> void:
	var font := get_theme_default_font()
	for label: Array in PerkSystem.labels():
		var world_size := float(label[3])
		var px := clampi(roundi(world_size * zoom), 12, 24)
		# De longe só cabem os nomes das classes.
		if world_size < 25.0 and zoom < 0.7:
			continue
		var spot := Vector2(label[1], label[2])
		var text := String(label[0])
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := _pan + spot * zoom + Vector2(-width / 2.0, px * 0.35)
		if world_size >= 25.0 and zoom < ICONS_FROM:
			at.x += signf(roundf(spot.x / 200.0)) * width / 2.0
		_over.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.9))
		_over.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint(spot, 1 if world_size >= 25.0 else 3).lightened(0.35))
	var id := shown()
	if not _pos.has(id):
		return
	var path := PerkSystem.path_to(id)
	if path.size() > 1:
		var before: Vector2 = _pan + _pos[PerkSystem.entry_of(path[0])] * zoom
		for step in path:
			var here: Vector2 = _pan + _pos[step] * zoom
			_over.draw_line(before, here, Color("fff3c4"), 3.0)
			before = here
	var at: Vector2 = _pan + _pos[id] * zoom
	var r := maxf(6.0, float(RADIUS[PerkSystem.kind(id)]) * zoom) + 6.0
	_over.draw_arc(at, r, 0, TAU, 40, Color("fff3c4") if has_focus() else Color("d8c79a"), 3.0 if has_focus() else 2.0)
	var title := String(PerkSystem.get_perk(id).name)
	var wide := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var box := Rect2(at + Vector2(-wide / 2.0 - 8.0, r + 6.0), Vector2(wide + 16.0, 24.0))
	box.position.x = clampf(box.position.x, 4.0, maxf(4.0, size.x - box.size.x - 4.0))
	if box.end.y > size.y - 4.0:
		box.position.y = at.y - r - 6.0 - box.size.y
	_over.draw_rect(box, Color(0.05, 0.04, 0.03, 0.9))
	_over.draw_rect(box, Color(GOLD, 0.6), false, 1.0)
	_over.draw_string(font, box.position + Vector2(8, 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("f3e6c8"))
