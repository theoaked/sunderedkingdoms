extends Node2D
class_name StableYard
## Haras do overworld: cochos, feno, selas e os animais das baias e do
## cercado. O lote, a cerca e a cocheira são do gerador (house_furniture.json,
## `stables`); aqui fica só o que se mexe ou passa na frente de alguém.
## Cada haras nasce perto da tela e some quando o jogador se afasta.

const DATA_PATH := "res://data/house_furniture.json"
const LAYOUT_PATH := "res://data/world_layout.json"
const ATLAS := preload("res://assets/tiles/houses_large.png")
const MOUNT_SPRITE := "res://scripts/visual/mount_sprite.gd"
const TILE := 32
## Linha do acabamento em houses_large.png e peças de tools/build_houses.py.
const ATLAS_ROW := 320
const GATE := Rect2(960, 192, 256, 32)
const HAY := Rect2(960, 224, 64, 48)
const TROUGH := Rect2(1024, 224, 64, 48)
const RACK := Rect2(1088, 224, 64, 48)
const BALE := Rect2(1152, 224, 64, 48)
## Montarias à mostra em cada bioma.
const HERD := {
	"forest": ["cavalo_castanho", "cavalo_tordilho", "cervo_ruivo"],
	"plains": ["cavalo_castanho", "cavalo_baio", "cavalo_negro"],
	"desert": ["camelo_areia", "camelo_escuro", "lagarto_ocre"],
	"snow": ["lobo_neve", "lobo_cinza", "urso_pardo"],
}
## Distâncias (células) para montar e desmontar.
const NEAR := 30.0
const FAR := 38.0
const SCAN := 0.4
const PACE := 24.0

var stables: Dictionary = {}     # assentamento -> dados do lote
var yards: Dictionary = {}       # assentamento -> Node2D montado
var _animals: Array[Dictionary] = []
var _scan := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	stables = data.get("stables", {})
	for s: Dictionary in layout.settlements:
		if stables.has(s.id):
			stables[s.id].biome = s.biome
	for b: Dictionary in data.buildings:
		if b.kind == "stable":
			stables[b.place].finish = int(b.finish)

func _process(delta: float) -> void:
	_scan -= delta
	if _scan <= 0.0:
		_scan = SCAN
		_refresh()
	for a in _animals:
		_walk(a, delta)

func _refresh() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var at := player.global_position / TILE
	for sid: String in stables:
		var r: Array = stables[sid].rect
		var away := at.distance_to(Vector2(r[0] + r[2] / 2.0, r[1] + r[3] / 2.0))
		if away < NEAR and not yards.has(sid):
			_build(sid)
		elif away > FAR and yards.has(sid):
			_animals = _animals.filter(func(a: Dictionary) -> bool: return a.place != sid)
			yards[sid].queue_free()
			yards.erase(sid)

func _build(sid: String) -> void:
	var spec: Dictionary = stables[sid]
	var yard := Node2D.new()
	yard.name = "Yard_" + sid
	yard.y_sort_enabled = true
	add_child(yard)
	yards[sid] = yard
	_rng.seed = hash(sid)
	var o := Vector2(spec.rect[0], spec.rect[1]) * TILE
	var pen := Vector2(spec.yard[0], spec.yard[1]) * TILE
	# Peça e o ponto do chão em que ela se apoia (centro da base).
	for piece: Array in [[GATE, o + Vector2(128, 96)], [BALE, o + Vector2(288, 32)], [RACK, o + Vector2(288, 96)],
			[TROUGH, pen + Vector2(66, 62)], [HAY, pen + Vector2(190, 62)]]:
		var sprite := Sprite2D.new()
		sprite.texture = ATLAS
		sprite.region_enabled = true
		var src: Rect2 = piece[0]
		sprite.region_rect = Rect2(src.position + Vector2(0, int(spec.finish) * ATLAS_ROW), src.size)
		sprite.offset = Vector2(0, -src.size.y / 2.0)
		sprite.position = piece[1]
		yard.add_child(sprite)
	var herd := _herd(String(spec.biome))
	if herd.is_empty():
		return
	for i in 3:
		var resting := _animal(herd[i % herd.size()], yard, o + Vector2(64 + i * 64, 78))
		if resting:
			resting.call("set_motion", Vector2.DOWN, false)
	# Uma raia por animal: ninguém atravessa ninguém.
	var left := pen.x + TILE + 30
	var right := pen.x + (int(spec.yard[2]) - 1) * TILE - 30
	for i in 3:
		var pos := Vector2(_rng.randf_range(left, right), pen.y + 74 + i * 34)
		var node := _animal(herd[(i + 1) % herd.size()], yard, pos)
		if node:
			_animals.append({"place": sid, "node": node, "left": left, "right": right, "goal": pos.x,
				"wait": _rng.randf_range(0.5, 4.0)})
			node.call("set_motion", Vector2.LEFT if i % 2 else Vector2.RIGHT, false)

## IDs do bioma que o jogo conhece hoje.
func _herd(biome: String) -> Array:
	var mounts := get_node_or_null("/root/Mounts")
	if mounts == null or not mounts.has_method("catalog") or not ResourceLoader.exists(MOUNT_SPRITE):
		return []
	var known: Dictionary = mounts.call("catalog")
	return HERD.get(biome, []).filter(func(id: String) -> bool: return known.has(id))

func _animal(id: String, yard: Node2D, pos: Vector2) -> Node2D:
	var node := (load(MOUNT_SPRITE) as GDScript).new() as Node2D
	if node == null:
		return null
	node.position = pos
	yard.add_child(node)
	node.call("setup", id)
	return node

## Anda um pouco, para, olha para baixo como quem pasta e recomeça.
func _walk(a: Dictionary, delta: float) -> void:
	var node: Node2D = a.node
	if a.wait > 0.0:
		a.wait -= delta
		if a.wait <= 0.0:
			a.goal = _rng.randf_range(a.left, a.right)
			node.call("set_motion", Vector2(signf(a.goal - node.position.x), 0), true)
		return
	node.position.x = move_toward(node.position.x, a.goal, PACE * delta)
	if is_equal_approx(node.position.x, a.goal):
		a.wait = _rng.randf_range(2.0, 7.0)
		var side := Vector2.LEFT if _rng.randf() < 0.5 else Vector2.RIGHT
		node.call("set_motion", Vector2.DOWN if _rng.randf() < 0.3 else side, false)
