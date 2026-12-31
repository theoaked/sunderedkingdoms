extends Node2D
## Raízes que sobem do chão e se fecham nas pernas de quem ficou preso. Vive como filho
## do preso e some sozinho. Só visual, em pixels inteiros como o resto da arte.

const DARK := Color(0.16, 0.1, 0.07)
const BARK := Color(0.45, 0.29, 0.16)
const LIT := Color(0.68, 0.48, 0.26)
const LEAF := Color(0.42, 0.75, 0.32)
const FEET := 18.0
const GROW := 0.22
const FADE := 0.3
## [de onde sai, para onde se curva, altura]
const ROOTS := [[-20.0, 8.0, 21.0], [18.0, -11.0, 18.0], [-9.0, 12.0, 13.0], [9.0, -10.0, 26.0], [1.0, -13.0, 10.0]]

var _time := 1.5
var _age := 0.0

static func start(who: Node2D, seconds: float) -> void:
	var old := who.get_node_or_null("RootGrip")
	if old:
		old.name = "RootGripOld"
		old.queue_free()
	var me: Node2D = load("res://scripts/vfx/root_grip.gd").new()
	me.name = "RootGrip"
	me._time = seconds
	me.z_index = 1
	who.add_child(me)

func _process(delta: float) -> void:
	_age += delta
	if _age >= _time:
		queue_free()
	modulate.a = clampf((_time - _age) / FADE, 0.0, 1.0)
	queue_redraw()

func _draw() -> void:
	for i in ROOTS.size():
		var root: Array = ROOTS[i]
		var grown := clampf((_age - i * 0.03) / GROW, 0.0, 1.0)
		var points: Array[Vector2] = []
		for s in int(root[2] * grown) + 1:
			var t := s / float(root[2])
			points.append(Vector2(lerpf(root[0], root[1], t * t) + sin(t * 9.0 + i) * 2.0, FEET + (i % 3) - s).round())
		# Mais grossa embaixo, fina na ponta.
		for s in points.size():
			var wide := roundf(lerpf(4.0, 1.0, s / float(root[2])))
			draw_rect(Rect2(points[s] - Vector2(1.0, 1.0), Vector2(wide + 2.0, 3.0)), DARK)
		for s in points.size():
			var wide := roundf(lerpf(4.0, 1.0, s / float(root[2])))
			draw_rect(Rect2(points[s], Vector2(wide, 1.0)), BARK)
			draw_rect(Rect2(points[s], Vector2(1.0, 1.0)), LIT)
		if grown >= 1.0:
			var twig: Vector2 = points[points.size() / 2]
			draw_rect(Rect2(twig + Vector2(3.0, -1.0), Vector2(3.0, 2.0)), LEAF)
