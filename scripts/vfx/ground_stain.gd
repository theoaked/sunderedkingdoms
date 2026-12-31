extends Node2D
## Área de uma habilidade no chão, sem contorno: a borda irregular mostra até
## onde ela vai. Filha de quem desenha o efeito, sempre debaixo dos pés dos
## personagens. Só visual: a área atingida continua sendo `radius`.
##
##   var stain := Stain.under(self, "flames")   # tema de area_art.gd
##   stain.paint(raio, cor)                     # a cada quadro

const SHADER := preload("res://scripts/vfx/ground_stain.gdshader")
const CIRCLE := 0
const CONE := 1
const LINE := 2
const WAVE := 3
## Tema: [quanto a borda varia, tamanho das ondas, pontas para fora].
const EDGES := {
	"sparks": [0.2, 0.05, 0.16], "shadows": [0.24, 0.035, 0.2], "smoke": [0.26, 0.022, 0.0], "corruption": [0.24, 0.024, 0.0],
	"flames": [0.24, 0.045, 0.14], "arrows": [0.24, 0.05, 0.12], "rocks": [0.18, 0.06, 0.12], "hands": [0.22, 0.04, 0.1],
	"brambles": [0.22, 0.05, 0.16], "sunbeams": [0.16, 0.04, 0.12], "flowers": [0.2, 0.035, 0.0], "petals": [0.2, 0.04, 0.1],
	"runes": [0.18, 0.05, 0.1], "blades": [0.18, 0.05, 0.16], "shields": [0.14, 0.05, 0.0], "winds": [0.2, 0.03, 0.1],
	"ice": [0.18, 0.05, 0.22],
}
## Folga do quadro para as pontas passarem do raio.
const ROOM := 1.35

var radius := 0.0
var _box := 0.0

static func under(owner_fx: Node2D, theme: String, form := CIRCLE, dir := Vector2.RIGHT, side := 0.0, squash := 1.0) -> Node2D:
	var me: Node2D = load("res://scripts/vfx/ground_stain.gd").new()
	var edge: Array = EDGES.get(theme, EDGES.smoke)
	var ink := ShaderMaterial.new()
	ink.shader = SHADER
	for pair: Array in [["form", form], ["dir", dir.normalized()], ["side", side], ["squash", squash], ["seed", randf() * 60.0],
			["wobble", edge[0]], ["waves", edge[1]], ["spikes", edge[2]]]:
		ink.set_shader_parameter(pair[0], pair[1])
	me.material = ink
	me.z_as_relative = false
	me.z_index = -1
	me.show_behind_parent = true
	me.self_modulate.a = 0.0
	owner_fx.add_child(me)
	return me

func paint(p_radius: float, color: Color) -> void:
	self_modulate = color
	p_radius = maxf(p_radius, 4.0)
	if not is_equal_approx(p_radius, radius):
		radius = p_radius
		material.set_shader_parameter("radius", radius)
	if radius > _box:
		_box = radius
		queue_redraw()

func _draw() -> void:
	var half := ceilf(_box * ROOM) + 4.0
	draw_rect(Rect2(-half, -half, half * 2.0, half * 2.0), Color.WHITE)
