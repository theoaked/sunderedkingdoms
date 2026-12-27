extends Node2D
## Fogo-fátuo: uma chama azul que flutua e salta de ponto em ponto.

const SPEED := 150.0
var moving := false
var _goal := Vector2.ZERO
var _t := 0.0
var _gone := false
var _lamp: Node2D

func _ready() -> void:
	_lamp = DayLight.add_light(self, Vector2(0, -14), 110.0, Color(0.5, 0.85, 1.0))

func go(to: Vector2) -> void:
	_goal = to
	moving = true

func fade() -> void:
	_gone = true
	_lamp.queue_free()
	var out := create_tween()
	out.tween_property(self, "modulate:a", 0.0, 0.6)

func _process(delta: float) -> void:
	_t += delta
	if moving:
		global_position = global_position.move_toward(_goal, SPEED * delta)
		moving = global_position != _goal
	queue_redraw()

func _draw() -> void:
	var y := -16.0 + sin(_t * 2.4) * 4.0
	draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 7.0, Color(0.5, 0.85, 1.0, 0.18))
	draw_set_transform(Vector2.ZERO)
	for e: Array in [[13.0, 0.12], [9.0, 0.22], [5.5, 0.6], [3.0, 1.0]]:
		var tone := Color(0.45, 0.8, 1.0).lerp(Color.WHITE, clampf(e[1], 0.0, 1.0))
		draw_circle(Vector2(0, y), e[0] + sin(_t * 5.0 + e[0]) * 0.7, Color(tone, e[1]))
	# Fagulhas em pixels, como nas outras magias.
	for i in 6:
		var f := fposmod(_t * 0.6 + i * 0.29, 1.0)
		var at := Vector2(sin(_t * 1.7 + i * 2.1) * 8.0, y + 6.0 - f * 22.0).round()
		draw_rect(Rect2(at, Vector2(2, 2)), Color(0.75, 0.95, 1.0, sin(f * PI) * 0.9))
