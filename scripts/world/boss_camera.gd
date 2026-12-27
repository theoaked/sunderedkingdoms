extends Node
class_name BossCamera
## Enquadramento das salas de chefe (masmorras). Fora delas a câmera segue o
## player como sempre. Dentro da região `*_boss`, o centro da tela desliza
## para o centro da sala: o minimapa, as missões e as barras ficam sobre as
## paredes, não sobre a luta. Sala maior que a área livre da tela continua
## seguindo o player naquele eixo.
##
## Mexe só em `Camera2D.position`; o tremor (VFX) usa `offset`.

## Colunas laterais do HUD (minimapa e missões), em pixels de tela.
const HUD_SIDE := 210.0
## Quanto a câmera ainda acompanha o player na vertical: solta a fileira de
## baixo da barra de magias sem tirar o chefe da tela.
const FOLLOW_Y := 0.3
const BLEND_TIME := 0.45

var _room := Rect2()
var _weight := 0.0

func _ready() -> void:
	# Antes da Camera2D atualizar no mesmo quadro, para a imagem não tremer.
	process_priority = -10

func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var cam := player.get_node_or_null("Camera2D") as Camera2D if player else null
	if cam == null:
		return
	var room := _boss_room(player.global_position)
	if room.has_area():
		_room = room
	_weight = move_toward(_weight, 1.0 if room.has_area() else 0.0, delta / BLEND_TIME)
	var focus := focus_point(_room, player.global_position, cam.get_viewport_rect().size, cam.zoom)
	cam.position = (focus - player.global_position) * smoothstep(0.0, 1.0, _weight)

func _exit_tree() -> void:
	var player := get_tree().get_first_node_in_group("player")
	var cam := player.get_node_or_null("Camera2D") as Camera2D if player else null
	if cam:
		cam.position = Vector2.ZERO

## Ponto do mundo que fica no centro da tela com o player em `at`.
static func focus_point(room: Rect2, at: Vector2, screen: Vector2, zoom: Vector2) -> Vector2:
	var out := at
	if not room.has_area():
		return out
	var center := room.get_center()
	# Uma parede de cada lado pode ficar sob o HUD.
	if room.size.x - 64.0 <= (screen.x - HUD_SIDE * 2.0) / zoom.x:
		out.x = center.x
	if room.size.y - 64.0 <= screen.y / zoom.y:
		out.y = lerpf(center.y, at.y, FOLLOW_Y)
	return out

func _boss_room(at: Vector2) -> Rect2:
	var region: Dictionary = WorldRegions.region_at_world(WorldManager.current_map_id, at)
	if not String(region.get("id", "")).ends_with("_boss"):
		return Rect2()
	var r: Array = region.rects[0]
	return Rect2(float(r[0]) * 32.0, float(r[1]) * 32.0, float(r[2]) * 32.0, float(r[3]) * 32.0)
