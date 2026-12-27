class_name MountSprite
extends Node2D
## Animal de montaria. Origem no centro da célula, com as patas na mesma
## altura do pé dos personagens (CharacterVisual.FOOT_Y).
##
## Folha de tools/build_mounts.py: 4 linhas de passo e 4 de galope (cima,
## esquerda, baixo, direita). A coluna 0 é a pose parada.

const FOOT_Y := 12.0
const WALK_FPS := 9.0
const FRAMES := 8
const ROW_UP := 0
const ROW_LEFT := 1
const ROW_DOWN := 2
const ROW_RIGHT := 3

var mount_id := ""
var art: Dictionary = {}
var row := ROW_DOWN
var frame := 0
var gallop := false
var shadow := true
var _texture: Texture2D
var _moving := false
var _time := 0.0

func setup(id: String) -> void:
	mount_id = id
	art = Mounts.art(id)
	_texture = Mounts.texture(id)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()

## Vira para `dir` e anda no passo (animal solto).
func set_motion(dir: Vector2, moving: bool) -> void:
	if dir != Vector2.ZERO:
		row = row_for(dir)
	_moving = moving
	set_process(moving)
	pose(row, 1 + int(_time * WALK_FPS) % FRAMES if moving else 0, false)

func _process(delta: float) -> void:
	if not _moving:
		return
	_time += delta
	pose(row, 1 + int(_time * (WALK_FPS * 2.0 if gallop else WALK_FPS)) % FRAMES, gallop)

func pose(p_row: int, p_frame: int, p_gallop: bool) -> void:
	if p_row == row and p_frame == frame and p_gallop == gallop:
		return
	row = p_row
	frame = p_frame
	gallop = p_gallop
	queue_redraw()

## Onde fica o quadril do cavaleiro neste quadro.
func seat() -> Vector2:
	var at: Array = art.seats[row + (4 if gallop else 0)][frame]
	return Vector2(float(at[0]) - float(art.cell) / 2.0, float(at[1]) - float(art.ground) + FOOT_Y)

static func row_for(v: Vector2) -> int:
	if absf(v.x) > absf(v.y):
		return ROW_RIGHT if v.x > 0.0 else ROW_LEFT
	return ROW_DOWN if v.y > 0.0 else ROW_UP

func _draw() -> void:
	if _texture == null:
		return
	var side := row == ROW_LEFT or row == ROW_RIGHT
	if shadow:
		var ahead := float(art.body) * (1.0 if row == ROW_RIGHT else -1.0) if side else 0.0
		draw_set_transform(Vector2(ahead, FOOT_Y - 1.0), 0.0, Vector2(1.0, 0.3 if side else 0.5))
		draw_circle(Vector2.ZERO, 20.0 if side else 13.0, Color(0.05, 0.03, 0.1, 0.32))
		draw_set_transform(Vector2.ZERO)
	var c := float(art.cell)
	draw_texture_rect_region(_texture, Rect2(-c / 2.0, FOOT_Y - float(art.ground), c, c),
		Rect2(frame * c, (row + (4 if gallop else 0)) * c, c, c))

## Sai galopando e some. Usado quando o jogador desmonta.
func run_off(dir: Vector2) -> void:
	var way := dir.normalized() if dir != Vector2.ZERO else Vector2.DOWN
	row = row_for(way)
	gallop = true
	_moving = true
	set_process(true)
	var tween := create_tween()
	tween.tween_property(self, "position", position + way * 110.0, 0.7)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.45).set_delay(0.25)
	tween.tween_callback(queue_free)
