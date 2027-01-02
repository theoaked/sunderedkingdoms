extends Node2D
## O que um momento grande deixa no chão. As cores vêm do piso de cada célula,
## e água não guarda marca. Só visual: não muda passagem nem regra.

const Footsteps := preload("res://scripts/audio/player_footsteps.gd")
const GROUP := "ground_mark"
const MAX := 16
const FADE := 3.0
const CELL := 32
const SURFACES := ["grass", "leaves", "dirt", "ash", "sand", "snow", "ice", "wood", "stone"]
## terra exposta, fundo, borda clara, amassado em volta
const COLORS := {
	"grass": ["5b4128f2", "2c1f18ff", "9a7a4aff", "7d8c46a0"],
	"leaves": ["4d3724f2", "261b16ff", "86683fff", "5b5a30b8"],
	"dirt": ["6b4a2fd9", "33231bff", "ab8456ff", "8f6d4780"],
	"ash": ["3c3638e6", "1b181bff", "7a7072ff", "5a525480"],
	"sand": ["b08a52d9", "6e5232ff", "f0d596ff", "c9a66a99"],
	"snow": ["8296aae6", "3f4c5eff", "f7fcffff", "b9cbdcb0"],
	"ice": ["7fb0cc80", "2f5673ff", "f0fcffff", "b7e0f060"],
	"wood": ["5a3b2480", "21150fff", "a8794aff", "00000000"],
	"stone": ["4a474d73", "1f1d23ff", "a9a5a8ff", "00000000"],
}

## O que tinge a terra (cor e força) e a cor da brasa nas rachaduras.
const KINDS := {
	"crush": {},
	"burn": {"stain": "21171499", "heat": "ff9e33"},
	"frost": {"stain": "cfeefac8"},
	"rot": {"stain": "241a2ea8", "heat": "a55cff"},
	"holy": {"heat": "ffe28a"},
	"storm": {"stain": "1c1e2c80", "heat": "9fdcff"},
}

var radius := 60.0
var life := 12.0
## Chamas que ardem em cima da marca (`left` = segundos que faltam). Enquanto
## vivem, a luz é inteira; depois ela cai junto com as brasas.
var fire: Node2D
var _embers := 0.0
var _burnt := 0.0
var _lamp: Node2D
var _lamp_ink := Color.WHITE
var _age := 0.0
var _tick := 0.0
var _cells: Array = []

## Piso sob `pos` ("" = água: nada a marcar).
static func surface_at(pos: Vector2) -> String:
	var s: String = Footsteps.surface_at(pos)
	return "" if s == "water" else (s if s in SURFACES else "stone")

static func ink(surface: String, index: int) -> Color:
	return Color(COLORS[surface][index])

func setup(p_radius: float, spec: Dictionary, debris: Color) -> void:
	radius = p_radius
	var burning := float(fire.left) if fire else 0.0
	life = maxf(float(spec.get("life", 12.0)), burning + FADE)
	var heat_time := maxf(maxf(5.0, life * 0.5), burning + 1.0)
	# O shader apaga a última brasa neste instante.
	_embers = 1.15 * heat_time
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/vfx/ground_mark.gdshader")
	var palette := PackedVector4Array()
	for s: String in SURFACES:
		for c: String in COLORS[s]:
			var k := Color(c)
			palette.append(Vector4(k.r, k.g, k.b, k.a))
	m.set_shader_parameter("palette", palette)
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("seed", randf() * 90.0)
	var kind: Dictionary = KINDS.get(spec.get("mark", "crush"), {})
	var stain := Color(kind.get("stain", "00000000"))
	var heat := Color(kind.get("heat", "000000"))
	m.set_shader_parameter("stain", Vector4(stain.r, stain.g, stain.b, stain.a))
	m.set_shader_parameter("heat_ink", Vector3(heat.r, heat.g, heat.b))
	m.set_shader_parameter("heat_on", 1.0 if kind.has("heat") else 0.0)
	m.set_shader_parameter("heat_time", heat_time)
	m.set_shader_parameter("cracks", float(spec.get("cracks", 9)))
	m.set_shader_parameter("debris", Vector4(debris.r, debris.g, debris.b, debris.a))
	material = m

func _ready() -> void:
	add_to_group(GROUP)
	var all := get_tree().get_nodes_in_group(GROUP).filter(func(m: Node) -> bool: return not m.is_queued_for_deletion())
	if all.size() > MAX:
		all[0].queue_free()
	var map := get_parent().get_parent() as Node2D
	var indoors: bool = map != null and map.get("is_dungeon") == true
	var reach := radius * 1.3
	var from := Vector2i(((global_position - Vector2.ONE * reach) / CELL).floor())
	var to := Vector2i(((global_position + Vector2.ONE * reach) / CELL).floor())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var corner := Vector2(x, y) * CELL
			var s := surface_at(corner + Vector2.ONE * CELL * 0.5)
			# Nas masmorras a parede é desenhada na camada do piso.
			if not s.is_empty() and (Grid.is_walkable(Vector2i(x, y)) or not indoors):
				_cells.append([Rect2(corner - global_position, Vector2.ONE * CELL), SURFACES.find(s)])

## Raio do que arde: a chama que se espalha passa da marca.
func reach() -> float:
	return maxf(radius, float(fire.spell.radius) * float(fire.spell.spread[1])) if fire and "spell" in fire and fire.spell.has("spread") else radius

## Força da luz: 1 enquanto há chama, 0 quando a última brasa apaga.
func glow() -> float:
	return pow(clampf((_embers - _age) / maxf(_embers - _burnt, 0.1), 0.0, 1.0), 0.7)

## À noite a luz também abre o véu escuro (DayLight).
func shine(color: Color) -> void:
	_lamp_ink = color
	_lamp = DayLight.add_light(self, Vector2.ZERO, reach() * 1.5 + 24.0, color * 0.45)

func _process(delta: float) -> void:
	_age += delta
	if is_instance_valid(fire) and not fire.is_queued_for_deletion():
		_burnt = minf(_age, _embers - 0.1)
	if _lamp:
		_lamp.color = _lamp_ink * (0.45 * glow())
	if _age >= life:
		queue_free()
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.1
		material.set_shader_parameter("age", _age)
		material.set_shader_parameter("fade", clampf((_age - life + FADE) / FADE, 0.0, 1.0))

func _draw() -> void:
	for c: Array in _cells:
		draw_rect(c[0], Color(c[1] / 16.0, 0, 0))
