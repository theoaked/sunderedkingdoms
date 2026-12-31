extends Node2D
## O clarão da Lanterna do Coveiro: um anel de luz que cresce até o alcance.

const LIFE := 0.5
const GOLD := Color(1.0, 0.86, 0.5)
var _reach := 100.0
var _age := 0.0

static func burst(who: Node2D, reach: float) -> void:
	var me: Node2D = load("res://scripts/vfx/lantern_flash.gd").new()
	me._reach = reach
	me.position = who.position
	who.get_parent().add_child(me)
	VFX.spawn("holy_impact", who.global_position)

func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var t := _age / LIFE
	var r := _reach * (1.0 - pow(1.0 - t, 3.0))
	draw_circle(Vector2.ZERO, r, Color(GOLD, 0.16 * (1.0 - t)))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(GOLD, 0.9 * (1.0 - t)), 4.0 * (1.0 - t) + 1.0)
