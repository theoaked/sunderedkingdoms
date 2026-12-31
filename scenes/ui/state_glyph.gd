extends RefCounted
## Símbolos dos elementos, desenhados à mão: a placa usa para estados e
## fraquezas. A forma muda junto com a cor, para não depender só dela.

const STEP := 11.0
const COLORS := {"fire": Color(1.0, 0.52, 0.14), "ice": Color(0.6, 0.93, 1.0), "water": Color(0.35, 0.62, 1.0),
	"lightning": Color(1.0, 0.92, 0.35), "poison": Color(0.5, 0.95, 0.3), "blood": Color(0.98, 0.2, 0.24),
	"shadow": Color(0.8, 0.5, 1.0), "holy": Color(1.0, 0.95, 0.7)}

static func draw(ci: CanvasItem, element: String, at: Vector2, r: float) -> void:
	var c: Color = COLORS.get(element, Color.WHITE)
	ci.draw_circle(at, r + 1.5, Color(0.04, 0.03, 0.07, 0.85))
	match element:
		"fire": _shape(ci, at, r, [[0, -1], [.45, -.2], [.75, .3], [.4, .9], [-.4, .9], [-.75, .3], [-.3, -.1]], c)
		"water": _shape(ci, at, r, [[0, -1], [.6, .1], [.65, .55], [.3, .95], [-.3, .95], [-.65, .55], [-.6, .1]], c)
		"blood":
			for x: float in [-.45, .45]:
				_shape(ci, at + Vector2(x * r, 0), r * .75, [[0, -1], [.6, .3], [0, .95], [-.6, .3]], c)
		"lightning": _shape(ci, at, r, [[.25, -1], [-.6, .15], [-.05, .15], [-.25, 1], [.6, -.2], [.05, -.2]], c)
		"ice":
			for i in 3:
				var d := Vector2.from_angle(i * PI / 3.0 + PI / 2.0) * r
				ci.draw_line(at - d, at + d, c, 1.3)
		"poison":
			ci.draw_circle(at + Vector2(0, r * .3), r * .62, c)
			ci.draw_circle(at + Vector2(-r * .45, -r * .55), r * .32, c)
			ci.draw_circle(at + Vector2(r * .5, -r * .6), r * .25, c)
		"shadow":
			_shape(ci, at, r, [[-1, 0], [0, -.65], [1, 0], [0, .65]], c)
			ci.draw_circle(at, r * .3, Color(0.1, 0.03, 0.15))
		"holy":
			ci.draw_rect(Rect2(at + Vector2(-r * .2, -r), Vector2(r * .4, r * 2)), c)
			ci.draw_rect(Rect2(at + Vector2(-r * .7, -r * .55), Vector2(r * 1.4, r * .4)), c)

static func _shape(ci: CanvasItem, at: Vector2, r: float, points: Array, c: Color) -> void:
	var out := PackedVector2Array()
	for p: Array in points:
		out.append(at + Vector2(p[0], p[1]) * r)
	ci.draw_colored_polygon(out, c)
