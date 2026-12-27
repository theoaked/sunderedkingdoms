extends Node2D
## Notas musicais em pixels que sobem de quem toca.

const NOTE := [Vector2(3, 0), Vector2(3, 1), Vector2(3, 2), Vector2(3, 3), Vector2(3, 4), Vector2(4, 0), Vector2(5, 1),
	Vector2(1, 5), Vector2(2, 5), Vector2(3, 5), Vector2(1, 6), Vector2(2, 6), Vector2(3, 6)]
const COLORS := [Color(1.0, 0.85, 0.4), Color(0.6, 0.9, 1.0), Color(1.0, 0.65, 0.75)]
var _t := 0.0

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	for i in 3:
		var f := fposmod(_t * 0.32 + i / 3.0, 1.0)
		var side := -1.0 if i % 2 else 1.0
		var at := Vector2(side * (12.0 + f * 9.0) + sin(_t * 3.0 + i) * 2.0, -8.0 - f * 28.0).round()
		var tone := Color(COLORS[i], sin(f * PI))
		for p: Vector2 in NOTE:
			draw_rect(Rect2(at + p + Vector2.ONE, Vector2.ONE), Color(0.1, 0.06, 0.12, tone.a * 0.7))
		for p: Vector2 in NOTE:
			draw_rect(Rect2(at + p, Vector2.ONE), tone)
