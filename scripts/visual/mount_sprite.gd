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
var _trot: Dictionary = {}
var _first_contact := 0
var _cell := Vector2i.ZERO
var _mirrored := false
var _offset := Vector2.ZERO

func setup(id: String) -> void:
	mount_id = id
	art = Mounts.art(id)
	var species := Mounts.species(id)
	_trot = species.get("trot", {})
	_first_contact = int(species.contacts[0][0])
	_texture = Mounts.texture(id)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_resolve_pose()
	queue_redraw()

## Vira para `dir` e anda no passo (animal solto).
func set_motion(dir: Vector2, moving: bool) -> void:
	var facing := row_for(dir) if dir != Vector2.ZERO else row
	_moving = moving
	set_process(moving)
	pose(facing, 1 + int(_time * WALK_FPS) % FRAMES if moving else 0, false)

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
	_resolve_pose()
	queue_redraw()

## O relógio e o som usam o quadro lógico. Na folha, o primeiro apoio
## pode começar em outra coluna. De perfil, o trote usa a sequência de
## patas alternadas da primeira faixa, com a cadência e a elevação da corrida.
func _resolve_pose() -> void:
	_cell = Vector2i(frame, row + (4 if gallop else 0))
	_mirrored = false
	_offset = Vector2.ZERO
	if not gallop or frame == 0 or _trot.is_empty():
		return
	var view := ROW_LEFT if row == ROW_RIGHT else row
	var phase := posmod(frame - _first_contact, FRAMES)
	_cell.x = 1 + (int(_trot.first[view]) - 1 + phase) % FRAMES
	if view == ROW_LEFT:
		_cell.y = row
	elif view == ROW_DOWN and _trot.has("south_frames"):
		# No cervo, o quadro 1 original apoia os dois cascos e o 7 tem
		# uma falha no pescoço. Colunas negativas espelham a passada oposta.
		var column := int(_trot.south_frames[phase])
		_mirrored = column < 0
		_cell.x = absi(column)
	var source: Array = art.seats[_cell.y][_cell.x]
	var target_y := float(_trot.height[view]) - float(_trot.lift[phase % 4])
	# Deslocamos animal e cavaleiro juntos. A sombra continua no chão.
	_offset = Vector2(art.seats[row][0][0] - source[0], target_y - source[1])

## Onde fica o quadril do cavaleiro neste quadro.
func seat() -> Vector2:
	var at: Array = art.seats[_cell.y][_cell.x]
	return Vector2(float(at[0]) - float(art.cell) / 2.0, float(at[1]) - float(art.ground) + FOOT_Y) + _offset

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
	var origin := Vector2(-c / 2.0, FOOT_Y - float(art.ground)) + _offset
	if _mirrored:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect_region(_texture, Rect2(origin, Vector2.ONE * c), Rect2(Vector2(_cell) * c, Vector2.ONE * c))

## Sai galopando e some. Usado quando o jogador desmonta.
func run_off(dir: Vector2) -> void:
	var way := dir.normalized() if dir != Vector2.ZERO else Vector2.DOWN
	pose(row_for(way), 1, true)
	_moving = true
	set_process(true)
	var tween := create_tween()
	tween.tween_property(self, "position", position + way * 110.0, 0.7)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.45).set_delay(0.25)
	tween.tween_callback(queue_free)
