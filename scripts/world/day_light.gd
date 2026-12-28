class_name DayLight
extends Node2D
## Luz do dia no mundo aberto: manhã clara, tarde dourada, noite azulada com
## lampiões, janelas e fogueiras. O WorldManager cria um por mapa aberto;
## masmorras não têm.
##
## Como funciona: um véu multiplica a cor de tudo que está abaixo de `VEIL_Z`
## no mundo. De dia ele é uma cor só (ou nem é desenhado); quando escurece, a
## cor vem de um mapa de luz com 1/4 da resolução, em que cada luz é um sprite
## somado ao tom da noite. O custo não depende do tamanho do mapa nem do limite
## de luzes por item do PointLight2D. HUD, menus e mapas ficam em outra
## camada; números de dano e efeitos de magia têm z maior e não escurecem.
##
## Luzes: `DayLight.add_light(pai, pos, raio, cor)`, e `light_points(area)` do
## relevo (janelas, lampiões), pedido só para as células à vista.

const VEIL_Z := 2
const GROUP := "day_light"
## Pixels da tela por pixel do mapa de luz, e folga em volta da tela.
const SHRINK := 4
const MARGIN := 32
## Raio (px do mundo) da maior luz: até onde uma luz fora da tela aparece.
const REACH := 224.0
## Nomes de NPC sobem para cima do véu quando escurece.
const LABEL_Z := VEIL_Z + 1

const NIGHT := Color(0.38, 0.46, 0.74)
## Hora -> cor do véu. Entre dois pontos a passagem é suave.
const TINTS := [
	[0.0, NIGHT], [4.8, NIGHT], [5.7, Color(0.74, 0.62, 0.72)], [6.3, Color(1.0, 0.86, 0.76)],
	[7.0, Color.WHITE], [12.5, Color.WHITE], [15.0, Color(1.0, 0.965, 0.88)], [17.0, Color(1.0, 0.92, 0.77)],
	[18.0, Color(0.96, 0.72, 0.58)], [18.8, Color(0.60, 0.52, 0.70)], [19.5, NIGHT], [24.0, NIGHT],
]
const PLAYER_LIGHT := Color(0.50, 0.44, 0.30)
const PLAYER_RADIUS := 136.0
const SHOT_LIGHT := Color(0.62, 0.58, 0.50)

static var _glow_tex: GradientTexture2D

## Quanto as luzes estão acesas agora (0 = dia, 1 = noite fechada).
var dark := 0.0
## Luzes desenhadas no último quadro (testes e medições).
var drawn := 0

var _lightmap := SubViewport.new()
var _lights := Node2D.new()
var _veil := Node2D.new()
var _halos := Node2D.new()
var _view := Transform2D()
var _screen := Vector2.ZERO
var _batch: Array = []
var _points: Array = []
var _points_area := Rect2i()
var _labels_up := false
var _time := 0.0

# ------------------------------------------------------------------ API

## Luz noturna presa a `parent` (`pos` local). Some junto com ele.
static func add_light(parent: Node2D, pos: Vector2, radius: float, color: Color) -> Node2D:
	var lamp := Lamp.new()
	lamp.position = pos
	lamp.radius = radius
	lamp.color = color
	parent.add_child(lamp)
	return lamp

static func tint_at(hour: float) -> Color:
	for i in range(1, TINTS.size()):
		if hour <= TINTS[i][0]:
			var a: Array = TINTS[i - 1]
			return a[1].lerp(TINTS[i][1], smoothstep(a[0], TINTS[i][0], hour))
	return NIGHT

static func darkness_at(hour: float) -> float:
	return 1.0 - smoothstep(5.2, 6.6, hour) if hour < 12.0 else smoothstep(17.4, 19.2, hour)

class Lamp extends Node2D:
	var radius := 96.0
	var color := Color.WHITE

	func _enter_tree() -> void:
		add_to_group(GROUP)

# ------------------------------------------------------------------ montagem

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Depois da câmera, para o mapa de luz não atrasar um quadro.
	process_priority = 1000
	z_index = VEIL_Z
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _glow_tex == null:
		_glow_tex = _make_glow()
	_lightmap.transparent_bg = true
	_lightmap.disable_3d = true
	_lightmap.gui_disable_input = true
	_lightmap.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_lightmap)
	_lights.material = _blend(CanvasItemMaterial.BLEND_MODE_ADD)
	_lights.draw.connect(_draw_lights)
	_lightmap.add_child(_lights)
	_veil.material = _blend(CanvasItemMaterial.BLEND_MODE_MUL)
	_veil.draw.connect(_draw_veil)
	add_child(_veil)
	_halos.material = _blend(CanvasItemMaterial.BLEND_MODE_ADD)
	_halos.draw.connect(_draw_halos)
	add_child(_halos)
	_process(0.0)

static func _blend(mode: CanvasItemMaterial.BlendMode) -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = mode
	return m

static func _make_glow() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(0.8, 0.8, 0.8), Color(0.42, 0.42, 0.42), Color(0.12, 0.12, 0.12), Color.BLACK])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t

# ------------------------------------------------------------------ quadro

func _process(delta: float) -> void:
	_time += delta
	var hour := GameClock.hour()
	var tint := tint_at(hour)
	dark = darkness_at(hour)
	visible = tint != Color.WHITE
	_lightmap.render_target_update_mode = SubViewport.UPDATE_ALWAYS if dark > 0.0 else SubViewport.UPDATE_DISABLED
	_raise_labels(dark > 0.0)
	if not visible:
		drawn = 0
		return
	_view = get_canvas_transform()
	global_transform = _view.affine_inverse()
	var screen := get_viewport_rect().size
	if screen != _screen:
		_screen = screen
		_lightmap.size = Vector2i(((screen + Vector2.ONE * MARGIN * 2) / SHRINK).ceil())
		_veil.queue_redraw()
	if (dark > 0.0) != _veil.get_meta("lit", false):
		_veil.set_meta("lit", dark > 0.0)
		_veil.queue_redraw()
	_halos.visible = dark > 0.0
	if dark <= 0.0:
		drawn = 0
		_veil.self_modulate = tint
		return
	_veil.self_modulate = Color.WHITE
	_collect()
	_lights.set_meta("tint", tint)
	_lights.queue_redraw()
	_halos.queue_redraw()

## Luzes à vista: [posição, raio, cor, força do halo].
func _collect() -> void:
	_batch.clear()
	var area := (_view.affine_inverse() * Rect2(Vector2.ZERO, _screen)).grow(REACH)
	var cells := Rect2i(Vector2i((area.position / 32.0).floor()), Vector2i((area.size / 32.0).ceil()) + Vector2i.ONE)
	if not _points_area.encloses(cells):
		_points_area = cells.grow(8)
		var relief := get_tree().get_first_node_in_group("overworld_relief")
		_points = relief.light_points(_points_area) if relief and relief.has_method("light_points") else []
	for p: Dictionary in _points:
		if area.has_point(p.pos):
			_push(p.pos, p.radius, p.color, 0.30, true)
	for lamp: Lamp in get_tree().get_nodes_in_group(GROUP):
		if lamp.is_visible_in_tree() and area.has_point(lamp.global_position):
			_push(lamp.global_position, lamp.radius, lamp.color, 0.30, true)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		_push(player.global_position, PLAYER_RADIUS, PLAYER_LIGHT, 0.0, false)
	# Projéteis e efeitos no chão ficam embaixo do véu: cada um se ilumina.
	for n: Node in get_tree().get_nodes_in_group("projectile"):
		_push(n.global_position, 52.0, n.get_meta("shot_light", SHOT_LIGHT), 0.0, false)
	for n: Node in get_tree().get_nodes_in_group("portal_gate"):
		_push(n.global_position, 80.0, Color(0.35, 0.5, 0.8), 0.2, false)
	for n: Node in get_tree().get_nodes_in_group("vfx"):
		if n is Node2D and n.z_index < VEIL_Z and area.has_point(n.global_position):
			var params = n.get("params")
			var radius := float(params.get("radius", 40.0)) if params is Dictionary else 40.0
			_push(n.global_position, radius * 2.2, SHOT_LIGHT, 0.0, false)
	drawn = _batch.size()

func _push(pos: Vector2, radius: float, color: Color, halo: float, flicker: bool) -> void:
	var k := dark
	if flicker:
		# Cada chama treme no próprio ritmo, sem piscar.
		var phase := pos.x * 0.37 + pos.y * 0.61
		var wave := sin(_time * 5.3 + phase) * 0.6 + sin(_time * 11.7 + phase * 1.9) * 0.4
		k *= 1.0 + wave * 0.05
		radius *= 1.0 + wave * 0.015
	_batch.append([pos, radius, Color(color.r * k, color.g * k, color.b * k), halo])

func _draw_lights() -> void:
	var size := Vector2(_lightmap.size)
	_lights.draw_rect(Rect2(Vector2.ZERO, size), _lights.get_meta("tint", Color.WHITE))
	var to_map := Transform2D(0.0, Vector2.ONE / SHRINK, 0.0, Vector2.ONE * MARGIN / SHRINK) * _view
	_lights.draw_set_transform_matrix(to_map)
	for l: Array in _batch:
		_lights.draw_texture_rect(_glow_tex, Rect2(l[0] - Vector2.ONE * l[1], Vector2.ONE * l[1] * 2.0), false, l[2])

func _draw_veil() -> void:
	if dark > 0.0:
		_veil.draw_texture_rect(_lightmap.get_texture(), Rect2(-Vector2.ONE * MARGIN, Vector2(_lightmap.size) * SHRINK), false)
	else:
		_veil.draw_rect(Rect2(-Vector2.ONE * MARGIN, _screen + Vector2.ONE * MARGIN * 2), Color.WHITE)

## Brilho somado em volta da chama: a luz do véu só devolve a cor do dia.
func _draw_halos() -> void:
	_halos.draw_set_transform_matrix(_view)
	for l: Array in _batch:
		if l[3] > 0.0:
			var r: float = l[1] * 0.42
			_halos.draw_texture_rect(_glow_tex, Rect2(l[0] - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, l[2] * l[3])

func _raise_labels(up: bool) -> void:
	if up == _labels_up:
		return
	_labels_up = up
	for npc in get_tree().get_nodes_in_group("npc"):
		var label := npc.get("name_label") as CanvasItem
		if label:
			label.z_index = LABEL_Z if up else 0
