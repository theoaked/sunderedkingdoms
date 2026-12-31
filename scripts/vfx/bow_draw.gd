extends Node2D
## Corda puxada do tiro pesado (campo `pierce` da magia): a linha da mira fecha
## enquanto a força se junta na flecha. Vive como filho de quem atira e some com
## a conjuração (SpellCaster.cancel_channel). Só visual.

const GOLD := Color(1.0, 0.78, 0.3)
const HOT := Color(1.0, 0.97, 0.82)
## Abertura da mira no começo, em radianos.
const SPREAD := 0.42

var _who: Node2D
var _aim: Callable
var _time := 1.0
var _reach := 300.0
var _age := 0.0
var _dir := Vector2.RIGHT

static func start(who: Node2D, aim: Callable, seconds: float, reach: float) -> Node2D:
	var me: Node2D = load("res://scripts/vfx/bow_draw.gd").new()
	me._who = who
	me._aim = aim
	me._time = maxf(seconds, 0.05)
	me._reach = reach
	me._dir = aim.call(who)
	me.material = VFX.additive_material()
	me.z_index = 2
	who.add_child(me)
	return me

func _process(delta: float) -> void:
	_age += delta
	_dir = _aim.call(_who)
	var visual := _who.get_node_or_null("Visual")
	if visual and visual.has_method("aim_draw"):
		visual.aim_draw(_dir, clampf(_age / _time, 0.0, 1.0))
	queue_redraw()

func _draw() -> void:
	var k := clampf(_age / _time, 0.0, 1.0)
	var grown := k * k
	var tip := Vector2(0, -8) + _dir * 13.0
	var visual := _who.get_node_or_null("Visual")
	if visual and visual.has_method("bow_release_point"):
		tip = to_local(visual.bow_release_point(_dir))
	# Mira: duas linhas que se fecham numa só.
	for side: float in [-1.0, 1.0]:
		var way := _dir.rotated(side * SPREAD * (1.0 - k) * (1.0 - k))
		var from := tip + way * 14.0
		draw_polyline_colors([from, from + way * _reach * 0.45, from + way * _reach * (0.35 + 0.6 * k)],
			[Color(GOLD, 0.2 + 0.5 * grown), Color(GOLD, 0.12 + 0.3 * grown), Color(GOLD, 0.0)], 1.0 + k)
	# Faíscas sugadas para a ponta.
	for i in 9:
		var t := fmod(i * 0.37 + _age * 1.9, 1.0)
		var at := Vector2.from_angle(i * TAU / 9.0 + _age * 2.4) * lerpf(30.0, 3.0, t)
		draw_line(tip + at, tip + at * 0.72, Color(GOLD, t * (0.35 + 0.65 * k)), 1.5)
	var glow: Texture2D = VFX.texture("glow")
	var size := Vector2.ONE * lerpf(10.0, 44.0, grown)
	draw_texture_rect(glow, Rect2(tip - size / 2.0, size), false, Color(GOLD, 0.35 + 0.6 * k))
	# A flecha recua com a corda e esquenta.
	var tail := tip - _dir * (6.0 + 6.0 * k)
	var head := tip + _dir * (12.0 - 5.0 * k)
	var ink := GOLD.lerp(HOT, k)
	draw_line(tail, head, Color(ink, 0.5 + 0.5 * k), 2.0)
	draw_line(head, head - _dir.rotated(0.6) * 5.0, ink, 1.5)
	draw_line(head, head - _dir.rotated(-0.6) * 5.0, ink, 1.5)
	# Pronta: um anel fecha nos últimos instantes.
	var last := clampf((k - 0.7) / 0.3, 0.0, 1.0)
	if last > 0.0:
		draw_arc(tip, lerpf(24.0, 6.0, last), 0.0, TAU, 24, Color(HOT, last), 1.5)
