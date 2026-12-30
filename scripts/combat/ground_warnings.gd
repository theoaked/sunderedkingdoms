extends Node2D
## Avisos no chão: células que enchem de cor até o golpe cair. Desenha e conta
## o tempo; quem criou decide o que acontece quando vencem (`tick`).
##
## Usado pelas lutas dos finais (FinaleFight) e pelos golpes pesados das
## criaturas (EnemySwing). Fica em (0, 0) do mapa, com as células em
## coordenadas do Grid.

const COLOR := Color(1.0, 0.32, 0.2)
const GROUP := "ground_warnings"

## {cells, left, delay, power, opts}. `power` 0 = só marca, não fere.
var items: Array = []

func _init() -> void:
	add_to_group(GROUP)

func add(cells: Array, delay: float, power := 1.0, opts := {}) -> Dictionary:
	var item := {"cells": cells.filter(func(c: Vector2i) -> bool: return Grid.is_walkable(c)),
		"left": delay, "delay": delay, "power": power, "opts": opts}
	items.append(item)
	queue_redraw()
	return item

func remove(item: Dictionary) -> void:
	items.erase(item)
	queue_redraw()

func clear() -> void:
	items.clear()
	queue_redraw()

## Conta o tempo e chama `land(aviso)` para cada um que venceu.
func tick(delta: float, land: Callable) -> void:
	for item: Dictionary in items.duplicate():
		item.left -= delta
		if item.left <= 0.0:
			items.erase(item)
			land.call(item)
	queue_redraw()

## Segundos até o primeiro golpe marcado em `cell`. INF = nenhum.
static func time_left(tree: SceneTree, cell: Vector2i) -> float:
	var left := INF
	for marks in tree.get_nodes_in_group(GROUP):
		for item: Dictionary in marks.items:
			if item.power > 0.0 and cell in item.cells:
				left = minf(left, item.left)
	return left

func _draw() -> void:
	for item: Dictionary in items:
		var color: Color = item.opts.get("color", COLOR)
		var ready: float = 1.0 - item.left / maxf(item.delay, 0.01)
		for c: Vector2i in item.cells:
			var r := Rect2(Vector2(c * Grid.TILE), Vector2(Grid.TILE, Grid.TILE)).grow(-1.0)
			draw_rect(r, Color(color, 0.16 + 0.12 * ready))
			draw_rect(Rect2(r.get_center() - r.size * ready * 0.5, r.size * ready), Color(color, 0.3))
			draw_rect(r, Color(color, 0.85), false, 1.0)
