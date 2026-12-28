class_name WorldStretch
extends RefCounted
## Quanto o overworld cresceu em volta das cidades ampliadas. `stretch`, em
## data/world_layout.json, liga cada célula do mapa de 900 x 600 à célula de
## hoje: `x` e `y` são trechos lineares [antes, depois]; `local` soma um
## deslocamento só numa faixa do outro eixo (a cidade de Solmorto afasta o
## deserto a leste dela, mas não a estrada do Bastião para Altarrubra).
##
## Usam: o gerador (de que ponto do desenho veio cada célula) e a migração
## dos saves (para onde foi cada célula).
const LAYOUT := "res://data/world_layout.json"

static var _data: Dictionary = {}

static func _load() -> void:
	if _data.is_empty():
		_data = (JSON.parse_string(FileAccess.get_file_as_string(LAYOUT)) as Dictionary)["stretch"]

static func _at(v: float, knots: Array, from: int, to: int) -> float:
	var last := knots.size() - 1
	if v <= knots[0][from]:
		return knots[0][to] + v - knots[0][from]
	for i in last:
		if v <= knots[i + 1][from]:
			return lerpf(knots[i][to], knots[i + 1][to], inverse_lerp(knots[i][from], knots[i + 1][from], v))
	return knots[last][to] + v - knots[last][from]

static func _flat(v: float, knots: Array) -> float:
	return _at(clampf(v, knots[0][0], knots[-1][0]), knots, 0, 1)

static func _extra(p: Vector2) -> Vector2:
	var out := Vector2.ZERO
	for e: Dictionary in _data["local"]:
		if e["axis"] == "x":
			out.x += _flat(p.x, e["add"]) * _flat(p.y, e["where"])
		else:
			out.y += _flat(p.y, e["add"]) * _flat(p.x, e["where"])
	return out

## Célula do mapa antigo -> célula de hoje.
static func to_world(p: Vector2) -> Vector2:
	_load()
	return Vector2(_at(p.x, _data["x"], 0, 1), _at(p.y, _data["y"], 0, 1)) + _extra(p)

## Célula de hoje -> célula do mapa antigo.
static func to_base(p: Vector2) -> Vector2:
	_load()
	var out := Vector2(_at(p.x, _data["x"], 1, 0), _at(p.y, _data["y"], 1, 0))
	for i in 5:
		var e := p - _extra(out)
		out = Vector2(_at(e.x, _data["x"], 1, 0), _at(e.y, _data["y"], 1, 0))
	return out
