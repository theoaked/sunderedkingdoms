extends Node2D
## Fugitivo de uma etapa `chase`: espera o jogador chegar perto e corre pelo
## caminho até o destino. Um pouco mais lento que o jogador, então quem não para
## alcança. Chegando ao destino, some e a perseguição recomeça do começo.

signal caught
signal escaped

## Células: a que distância foge e a que distância é pego.
const SPOOK := 6
const GRAB := 1
## px/s. O jogador a pé faz 139.
const SPEED := 112.0
const VisualScript := preload("res://scripts/visual/character_visual.gd")

var path: Array[Vector2i] = []
var running := false
var _next := 0
var _done := false
var _visual: Node2D
var _speed := SPEED

func setup(step: Dictionary, p_path: Array[Vector2i]) -> void:
	path = p_path
	_speed = float(step.get("speed", SPEED))
	set_meta("appearance_id", String(step.npc))
	name = "Fugitivo"
	var tag := Label.new()
	tag.text = String(step.name)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = Vector2(-70, -46)
	tag.size = Vector2(280, 28)
	tag.scale = Vector2(0.5, 0.5)
	tag.add_theme_font_size_override("font_size", 20)
	tag.add_theme_color_override("font_color", Color(1.0, 0.72, 0.4))
	tag.add_theme_color_override("font_outline_color", Color.BLACK)
	tag.add_theme_constant_override("outline_size", 6)
	add_child(tag)

func _ready() -> void:
	add_to_group("quest_chase")
	_visual = VisualScript.new()
	_visual.name = "Visual"
	add_child(_visual)

func _draw() -> void:
	draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 10.0, Color(0.048, 0.026, 0.09, 0.54))

func cell() -> Vector2i:
	return Grid.world_to_cell(global_position)

## Parte do caminho já corrida, de 0 a 1.
func progress() -> float:
	return float(_next) / maxf(1.0, path.size())

func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if _done or player == null:
		return
	var gap := Grid.cell_distance(cell(), Grid.cell_of(player))
	if not running:
		if gap <= SPOOK and not player.stats.is_dead:
			running = true
			EventBus.toast_requested.emit(Lang.t("Está fugindo! Corra atrás."))
		return
	if gap <= GRAB:
		_done = true
		_move(Vector2.ZERO)
		caught.emit()
		return
	if _next >= path.size():
		_done = true
		escaped.emit()
		return
	var goal := Grid.cell_to_world(path[_next])
	var before := global_position
	global_position = global_position.move_toward(goal, _speed * delta)
	_move((global_position - before) / delta)
	if global_position.is_equal_approx(goal):
		_next += 1

func _move(v: Vector2) -> void:
	if _visual.has_method("set_motion"):
		_visual.set_motion(v)
