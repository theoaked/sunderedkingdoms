extends Node2D
## Chamas deixadas pelas Botas de Cinza. Queimam quem passa por cima.

const LIFE := 3.0
const TICK := 0.25
const States := preload("res://scripts/combat/states.gd")

var cell := Vector2i.ZERO
var owner_player: Node2D
var _age := 0.0
var _next := 0.0

static func leave(player: Node2D, at: Vector2i) -> void:
	var me: Node2D = load("res://scripts/world/ash_trail.gd").new()
	me.cell = at
	me.owner_player = player
	me.position = Grid.cell_to_world(at)
	var map := WorldManager.get_current_map()
	if map:
		map.add_child(me)

func _ready() -> void:
	add_to_group("ash_trail")

func _physics_process(delta: float) -> void:
	_age += delta
	_next -= delta
	queue_redraw()
	if _age >= LIFE or not is_instance_valid(owner_player):
		queue_free()
		return
	if _next > 0.0:
		return
	_next = TICK
	for e: Node2D in get_tree().get_nodes_in_group("enemy"):
		if Grid.cell_of(e) == cell and not e.stats.is_dead and not States.has(e, "burning"):
			if e.has_method("provoke"):
				e.provoke(owner_player)
			States.apply(e, "burning", 3.0, 3.0 + owner_player.stats.level * 0.6)

func _draw() -> void:
	var fade := clampf((LIFE - _age) / 0.6, 0.0, 1.0)
	for i in 5:
		var x := -11.0 + i * 5.5
		var h := (7.0 + 5.0 * sin(_age * 11.0 + i * 1.9)) * fade
		var base := 11.0 - absf(i - 2.0) * 1.5
		draw_colored_polygon(PackedVector2Array([Vector2(x - 4, base), Vector2(x, base - h - 5), Vector2(x + 4, base)]), Color(0.95, 0.38, 0.12, 0.75 * fade))
		draw_colored_polygon(PackedVector2Array([Vector2(x - 2, base), Vector2(x, base - h), Vector2(x + 2, base)]), Color(1.0, 0.82, 0.35, 0.85 * fade))
