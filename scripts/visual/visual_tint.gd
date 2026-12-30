extends RefCounted
## Cores e transparências temporárias do nó `Visual` de um personagem
## (auras, status, invisibilidade).
##
## Cada efeito põe a sua camada com `put` e tira com `drop`; a cor final é a
## de base vezes todas as camadas. Ninguém guarda "a cor de antes": quem
## guardava enquanto outro efeito estava ativo devolvia a cor errada no fim
## (o boneco ficava translúcido para sempre depois do Sumir).

const LAYERS := "tint_layers"
const BASE := "tint_base"

static func put(visual: CanvasItem, id: String, color: Color) -> void:
	if not visual.has_meta(LAYERS):
		visual.set_meta(BASE, visual.modulate)
		visual.set_meta(LAYERS, {})
	visual.get_meta(LAYERS)[id] = color
	_apply(visual)

static func drop(visual: CanvasItem, id: String) -> void:
	if not visual.has_meta(LAYERS):
		return
	var layers: Dictionary = visual.get_meta(LAYERS)
	layers.erase(id)
	_apply(visual)
	if layers.is_empty():
		visual.remove_meta(LAYERS)
		visual.remove_meta(BASE)

static func _apply(visual: CanvasItem) -> void:
	var color: Color = visual.get_meta(BASE)
	for layer: Color in visual.get_meta(LAYERS).values():
		color *= layer
	visual.modulate = color
