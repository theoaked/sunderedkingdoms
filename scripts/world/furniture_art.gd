extends RefCounted
class_name FurnitureArt
## Desenho da mobília nos estilos das cinco capitais. A arte e o catálogo
## vêm de tools/build_furniture.py (furniture.png e furniture.json).
##
## Pose: `pos` é sempre o canto noroeste, em pixels, da célula noroeste do
## móvel (célula * 32). O desenho pode subir além dessa
## célula. A sombra vem pintada.
##
## Ordem: um móvel de duas fileiras (cama) é desenhado em duas faixas, cada
## uma na sua fileira (ver `band` e depth_order.gd). Inteiro na fileira de
## baixo, ele passaria por cima de quem está ao lado da fileira de cima.
## `layer(kind) == "floor"` (tapete) vai antes de tudo, no piso.
##
## Faces: "s", "e", "w", "n". Para leste e oeste, largura e altura trocam.
## Quadros: baú 0 fechado e 1 aberto; lareira e luminária 0 a 3, em laço.

const DATA_PATH := "res://assets/tiles/furniture.json"
const FACINGS: Array[String] = ["s", "e", "n", "w"]
const FLAME_TIME := 0.16
const WHOLE := Vector2(-INF, INF)

static var _data: Dictionary = {}
static var _sheet: Texture2D
static var _textures: Dictionary = {}
## Ícones expostos: a textura precisa continuar viva depois do draw.
static var _icons: Dictionary = {}

static func _load() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_sheet = load("res://assets/tiles/furniture.png")
	return _data

static func kinds() -> Array:
	return _load().kinds.keys()

static func styles() -> Array:
	return _load().styles

static func has_kind(kind: String) -> bool:
	return _load().kinds.has(kind)

## {name, size: Vector2i, solid, sold, faces, function ("sleep", "store",
## "display", "light" ou ""), storage, frames, layer, has_slots}.
static func info(kind: String) -> Dictionary:
	var k: Dictionary = _load().kinds.get(kind, {})
	if k.is_empty():
		return {}
	return {"name": k.name, "size": Vector2i(int(k.size[0]), int(k.size[1])), "solid": k.solid, "sold": k.sold,
		"faces": FACINGS.duplicate(), "function": k.function, "storage": int(k.get("storage", 0)),
		"frames": int(k.frames), "layer": k.get("layer", "object"), "has_slots": k.has("slots")}

## Tamanho em células com o móvel virado para `facing`.
static func size(kind: String, facing := "s") -> Vector2i:
	var s: Array = _load().kinds[kind].size
	return Vector2i(int(s[1]), int(s[0])) if facing in ["e", "w"] else Vector2i(int(s[0]), int(s[1]))

static func layer(kind: String) -> String:
	return _load().kinds[kind].get("layer", "object")

## Células ocupadas a partir da célula noroeste.
static func cells(kind: String, cell: Vector2i, facing := "s") -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var s := size(kind, facing)
	for y in s.y:
		for x in s.x:
			out.append(cell + Vector2i(x, y))
	return out

## [x, y, w, h, dx, dy] do quadro, ou [] se não existir.
static func _frame(kind: String, style: String, facing: String, frame: int) -> Array:
	var list: Array = _load().sprites.get(kind, {}).get(style, {}).get(facing, [])
	return [] if list.is_empty() else list[posmod(frame, list.size())]

## `rows`: linhas do desenho a pintar, contadas a partir de `pos` (ver `band`).
static func draw(canvas: CanvasItem, kind: String, style: String, pos: Vector2, facing := "s", frame := 0, tint := Color.WHITE, rows := WHOLE) -> void:
	var f := _frame(kind, style, facing, frame)
	if f.is_empty():
		return
	var top := maxf(f[5], rows.x)
	var area := Vector2(f[2], minf(f[5] + f[3], rows.y) - top)
	if area.y <= 0.0:
		return
	canvas.draw_texture_rect_region(_sheet, Rect2(pos + Vector2(f[4], top), area), Rect2(Vector2(f[0], f[1] + top - f[5]), area), tint)

## Faixa do desenho que pertence à fileira `row` da base (0 = a mais ao norte).
## A de cima leva também tudo o que sobe, e a de baixo, a sombra.
static func band(kind: String, facing: String, row: int) -> Vector2:
	return Vector2(-INF if row == 0 else row * 32.0, INF if row == size(kind, facing).y - 1 else (row + 1) * 32.0)

## Retângulo do desenho em relação a `pos` (para seleção e recorte).
static func bounds(kind: String, style: String, facing := "s", frame := 0) -> Rect2:
	var f := _frame(kind, style, facing, frame)
	return Rect2() if f.is_empty() else Rect2(f[4], f[5], f[2], f[3])

static func texture(kind: String, style: String, facing := "s", frame := 0) -> AtlasTexture:
	var key := "%s/%s/%s/%d" % [kind, style, facing, frame]
	if not _textures.has(key):
		var f := _frame(kind, style, facing, frame)
		if f.is_empty():
			return null
		var tex := AtlasTexture.new()
		tex.atlas = _sheet
		tex.region = Rect2(f[0], f[1], f[2], f[3])
		_textures[key] = tex
	return _textures[key]

## Quadro da chama agora. Móveis sem animação ficam no quadro 0, e o baú
## só abre a pedido de quem desenha.
static func flame_frame(kind: String, cell := Vector2i.ZERO) -> int:
	if _load().kinds[kind].function != "light":
		return 0
	return (int(Time.get_ticks_msec() / (FLAME_TIME * 1000.0)) + (hash(cell) & 3)) % 4

## Âncoras dos itens expostos: [{pos: Vector2 (centro do ícone, a partir de
## `pos`), accepts: "weapon" | "helmet" | "armor" | "shield" | "any",
## size: lado do ícone em pixels}]. O ícone vai por cima do móvel.
static func slots(kind: String, facing := "s") -> Array:
	var out: Array = []
	for s: Dictionary in _load().kinds[kind].get("slots", {}).get(facing, []):
		out.append({"pos": Vector2(s.pos[0], s.pos[1]), "accepts": s.accepts, "size": float(s.size)})
	return out

## Desenha o ícone de um item exposto na âncora `index`.
static func draw_slot(canvas: CanvasItem, kind: String, pos: Vector2, facing: String, index: int, item_id: String) -> void:
	if not _icons.has(item_id):
		_icons[item_id] = SpriteLookup.for_item(item_id)
	var tex: Texture2D = _icons[item_id]
	var list := slots(kind, facing)
	if tex == null or index >= list.size():
		return
	var side: float = list[index].size
	canvas.draw_texture_rect(tex, Rect2((pos + list[index].pos - Vector2.ONE * side / 2.0).round(), Vector2.ONE * side), false)

## {pos: Vector2, radius: float, color: Color} ou {} se não ilumina.
static func light(kind: String, style: String, facing := "s") -> Dictionary:
	var l: Dictionary = _load().kinds[kind].get("light", {})
	if l.is_empty():
		return {}
	var p: Array = l.pos[style][facing]
	return {"pos": Vector2(p[0], p[1]), "radius": float(l.radius), "color": Color(String(l.colors.get(style, l.color)))}
