extends Node2D
## Luz dos momentos grandes (`BigMoment`). Vale a qualquer hora e nas masmorras:
## o véu do DayLight só escurece, então de dia ele não consegue clarear nada.
## Fica acima dos personagens e abaixo dos efeitos e do HUD.

const Z := 4
const MAX := 6
const RISE := 0.05

var _lights: Array[Dictionary] = []

func _init() -> void:
	z_index = Z
	z_as_relative = false
	process_priority = 1000
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://scripts/vfx/moment_light.gdshader")
	material = ink
	hide()

func add(pos: Vector2, radius: float, color: Color, strength: float, seconds: float) -> void:
	if _lights.size() >= MAX:
		_lights.pop_front()
	_lights.append({"pos": pos, "radius": radius, "color": color, "strength": strength, "time": seconds, "t": 0.0})
	show()

func clear() -> void:
	_lights.clear()
	hide()

func active() -> int:
	return _lights.size()

func _process(delta: float) -> void:
	if _lights.is_empty():
		return
	for l in _lights:
		l.t += delta
	_lights = _lights.filter(func(l: Dictionary) -> bool: return l.t < l.time)
	if _lights.is_empty():
		hide()
		return
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	global_position = view.position.floor()
	var spots := PackedVector3Array()
	var inks := PackedVector4Array()
	for l in _lights:
		var at: Vector2 = l.pos - global_position
		var fade := minf(l.t / RISE, 1.0) * pow(1.0 - l.t / l.time, 1.6)
		spots.append(Vector3(at.x, at.y, l.radius))
		inks.append(Vector4(l.color.r, l.color.g, l.color.b, l.strength * fade))
	spots.resize(MAX)
	inks.resize(MAX)
	material.set_shader_parameter("spots", spots)
	material.set_shader_parameter("inks", inks)
	material.set_shader_parameter("count", _lights.size())
	queue_redraw()

func _draw() -> void:
	var size := (get_canvas_transform().affine_inverse() * get_viewport_rect()).size
	draw_rect(Rect2(Vector2.ZERO, size + Vector2.ONE * 2.0), Color.WHITE)
