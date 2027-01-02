extends RefCounted
## A ordem das quatro figuras de cada cidade é praça oeste/leste, corte oeste/leste.
const Art := preload("res://scripts/world/architecture.gd")
const Layout := preload("res://scripts/world/sacred_layout.gd")
const God := Art.God
const TEMPLES := {
	"bastiao": preload("res://assets/tiles/sacred/bastiao.png"),
	"altarrubra": preload("res://assets/tiles/sacred/altarrubra.png"),
	"porto_bruma": preload("res://assets/tiles/sacred/porto_bruma.png"),
	"solmorto": preload("res://assets/tiles/sacred/solmorto.png"),
	"fortefrio": preload("res://assets/tiles/sacred/fortefrio.png"),
}
const BASES := {
	"bastiao": preload("res://assets/tiles/sacred/base_bastiao.png"),
	"altarrubra": preload("res://assets/tiles/sacred/base_altarrubra.png"),
	"porto_bruma": preload("res://assets/tiles/sacred/base_porto_bruma.png"),
	"solmorto": preload("res://assets/tiles/sacred/base_solmorto.png"),
	"fortefrio": preload("res://assets/tiles/sacred/base_fortefrio.png"),
}
const FAITH := {
	"bastiao": [God.SYLVARA, God.SOLVIA, God.AURELIA, God.SYLVARA],
	"altarrubra": [God.SOLVIA, God.MAELGOTH, God.AURELIA, God.KAELOR],
	"porto_bruma": [God.VAELEN, God.NOCTIS, God.VAELEN, God.AURELIA],
	"solmorto": [God.SOLVIA, God.NOCTIS, God.KAELOR, God.SOLVIA],
	"fortefrio": [God.VULKOR, God.KAELOR, God.AURELIA, God.VULKOR],
}
const PATRON := {"bastiao": God.SYLVARA, "altarrubra": God.AURELIA,
	"porto_bruma": God.VAELEN, "solmorto": God.SOLVIA, "fortefrio": God.VULKOR}
const OFFSETS := [Vector2i(-8,7), Vector2i(8,7), Vector2i(-36,-12), Vector2i(-28,-12)]
const RUINS := {
	Vector2i(-44,-51): God.MAELGOTH, Vector2i(-36,-51): God.KAELOR,
	Vector2i(-45,-46): God.NOCTIS, Vector2i(-35,-45): God.AURELIA, Vector2i(-42,-42): God.MAELGOTH,
}
var _city := {}
static var _miniatures := {}

func temple(parent: Node2D, place: String, origin: Vector2i, finish: int) -> void:
	var center := origin - Vector2i(20,-13)
	for i in OFFSETS.size():
		_city[center + OFFSETS[i]] = [place, FAITH[place][i], finish]
	# O atlas de candelabros segue a ordem das cidades em build_furniture.py.
	var lamp_row := TEMPLES.keys().find(place)
	for x in [144, 240]:
		var foot := Vector2(origin * 32) + Vector2(x, 306)
		var lamp := _piece(parent, preload("res://assets/tiles/sacred/lamps.png"), foot, Vector2(-48,-64))
		lamp.region_enabled = true
		lamp.region_rect = Rect2(0, lamp_row * 80, 64, 80)
	_statue(parent, Vector2(origin * 32) + Vector2(192,32), PATRON[place], finish, true)

func draw_statue(row: Node2D, cell: Vector2i) -> void:
	var p := Vector2(cell * 32)
	var style := Art.style_for(cell)
	var god: int = RUINS.get(cell, posmod(hash(cell), God.size()))
	if _city.has(cell):
		var city: Array = _city[cell]
		row.draw_texture(BASES[city[0]], p + Vector2(-16,5))
		god = city[1]
		style = city[2]
	elif RUINS.has(cell):
		style = Art.MATERIALS.find("ruin")
	row.draw_texture_rect_region(Art.STATUES, Rect2(p + Vector2(-16,-28), Vector2(64,64)),
		Rect2(god * 64, style * 64, 64, 64))

## O ponto de ordenação é o pé da peça, independentemente da altura do recorte.
func _piece(parent: Node2D, texture: Texture2D, foot: Vector2, offset: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = foot
	sprite.offset = offset
	sprite.centered = false
	parent.add_child(sprite)
	return sprite

func _statue(parent: Node2D, foot: Vector2, god: int, style: int, miniature := false) -> void:
	var cell := Vector2i(god, style)
	var region := Rect2i(cell * 64, Vector2i(64,64))
	if miniature:
		# Recorte inteiro para o altar. A base fica no mesmo pixel em qualquer zoom.
		if not _miniatures.has(cell):
			var image := Art.STATUES.get_image().get_region(region)
			image.resize(36, 36, Image.INTERPOLATE_NEAREST)
			_miniatures[cell] = ImageTexture.create_from_image(image)
		_piece(parent, _miniatures[cell], foot, Vector2(-18,-32))
		return
	var sprite := _piece(parent, Art.STATUES, foot, Vector2(-32,-57))
	sprite.region_enabled = true
	sprite.region_rect = Rect2(region)

func field(parent: Node2D, floor_layer: Node2D) -> void:
	var p := Vector2(Layout.KAELOR * 32)
	_piece(floor_layer, preload("res://assets/tiles/sacred/kaelor.png"), p, Vector2(-144,-172))
	for side: int in [-1,1]:
		_piece(parent, preload("res://assets/tiles/sacred/pillar.png"), p + Vector2(50*side,-76), Vector2(-60,-66))
		_piece(parent, preload("res://assets/tiles/sacred/candles.png"), p + Vector2(102*side,-29), Vector2(-48,-46))
		_piece(parent, preload("res://assets/tiles/sacred/candles.png"), p + Vector2(66*side,17), Vector2(-48,-46))
	_piece(parent, preload("res://assets/tiles/sacred/table.png"), p + Vector2(0,-84), Vector2(-56,-32))
	_statue(parent, p + Vector2(0,-83), God.KAELOR, Art.MATERIALS.find("ruin"))
	_piece(floor_layer, preload("res://assets/tiles/sacred/nove.png"), Vector2(Layout.NINE * 32), Vector2(-104,-109))
