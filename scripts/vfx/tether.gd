extends Node2D
## Cordão do puxão (EnemySwing): raiz, atadura ou corrente entre dois
## personagens, em quadradinhos de 2 px. Some sozinho.

const LIFE := 0.45
var from: Node2D
var to: Node2D
var ink := Color.WHITE
## Sem ninguém preso, vai até aqui e volta.
var reach := Vector2.ZERO
var _age := 0.0

func _ready() -> void:
	z_index = 5
	add_to_group("vfx")

func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE or not is_instance_valid(from) or (to != null and not is_instance_valid(to)):
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var a := to_local(from.global_position + Vector2(0, -6))
	var b := to_local((to.global_position if to else reach) + Vector2(0, -6))
	var out := clampf(_age / 0.08, 0.0, 1.0) if to else sin(PI * _age / LIFE)
	b = a.lerp(b, out)
	var side := (b - a).normalized().orthogonal()
	for i in int(a.distance_to(b) / 3.0):
		var p := a.move_toward(b, i * 3.0) + side * sin(i * 0.9 + _age * 20.0) * 1.5
		draw_rect(Rect2(p.round() + Vector2(-1, 0), Vector2(3, 3)), ink.darkened(0.55))
		draw_rect(Rect2(p.round() + Vector2(-1, 0), Vector2(2, 2)), ink if i % 3 else ink.lightened(0.3))
