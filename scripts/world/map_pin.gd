class_name MapPin
extends RefCounted
## O marcador que o jogador põe no mapa-múndi. Só existe um; os dois mapas o
## desenham e ele vai no save.

const COLOR := Color(1.0, 0.28, 0.24)

## Mapa em que está ("" = nenhum marcador).
static var map_id := ""
static var cell := Vector2i.ZERO

static func place(map: String, at: Vector2i) -> void:
	map_id = map
	cell = at

static func reset() -> void:
	place("", Vector2i.ZERO)

static func is_on(map: String) -> bool:
	return not map_id.is_empty() and map_id == map

## Centro da célula marcada.
static func world_pos(tile_size: Vector2) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * tile_size

## A ponta do desenho fica no lugar marcado.
static func draw(ci: CanvasItem, at: Vector2, scale := 1.0) -> void:
	MapIcons.draw(ci, "pin", at + Vector2(0.0, -8.0 * scale), scale)

## Marcador fora da vista: seta na borda de `rect`, com o desenho ao lado.
static func draw_away(ci: CanvasItem, rect: Rect2, target: Vector2) -> void:
	var center := rect.get_center()
	var dir := (target - center).normalized()
	QuestTarget.draw_arrow(ci, rect, target, {"color": COLOR, "focused": true, "stack": 0})
	MapIcons.draw(ci, "pin", QuestTarget.clamp_to_rect(center, dir, rect) - dir * 17.0)

static func serialize() -> Dictionary:
	return {} if map_id.is_empty() else {"map": map_id, "cell": [cell.x, cell.y]}

static func deserialize(saved: Variant) -> void:
	reset()
	if saved is Dictionary and saved.get("cell") is Array and saved.cell.size() == 2:
		place(String(saved.get("map", "")), Vector2i(int(saved.cell[0]), int(saved.cell[1])))
