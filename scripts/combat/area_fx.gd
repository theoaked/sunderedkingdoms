extends Node2D
class_name AreaFX
## Efeito visual de magia em área (ex: Redemoinho). Uma onda que se abre de
## 30% até `radius` enquanto some, e depois se remove sozinho. Criado em
## runtime pelo SpellCaster (`AreaFX.new()`), sem cena própria.

var radius: float = 64.0
var color: Color = Color(1, 1, 1)
var duration: float = 0.25

var _t: float = 0.0
var _stain: Node2D

func _ready() -> void:
	z_index = 1
	_stain = preload("res://scripts/vfx/ground_stain.gd").under(self, "rocks", 3)

func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var k := clampf(_t / duration, 0.0, 1.0)
	var r := radius * lerpf(0.3, 1.0, k)
	var c := Color(color.r, color.g, color.b, 0.9 * (1.0 - k))
	_stain.paint(r, c)
