extends Node2D
## A corda do gancho, esticada por um instante entre duas pontas.

const LIFE := 0.24
var _a: Node2D
var _b: Node2D
var _age := 0.0

static func throw(from: Node2D, to: Node2D) -> void:
	var me: Node2D = load("res://scripts/vfx/hook_rope.gd").new()
	me._a = from
	me._b = to
	me.z_index = 3
	from.get_parent().add_child(me)

func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE or not is_instance_valid(_a) or not is_instance_valid(_b):
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var a := to_local(_a.global_position) + Vector2(0, -8)
	var b := a.lerp(to_local(_b.global_position) + Vector2(0, -6), minf(1.0, _age / 0.07))
	draw_line(a, b, Color("3a2415"), 4.0)
	draw_line(a, b, Color("c9a56a"), 2.0)
	var dir := (b - a).normalized()
	draw_arc(b, 5.0, dir.angle() - 1.9, dir.angle() + 1.9, 10, Color("d7dde2"), 2.5)
