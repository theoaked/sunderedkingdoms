class_name RiderRig
extends Node2D
## Cavaleiro: o personagem com todo o equipamento, sentado na montaria.
##
## Não há folha própria de "montado". Cada camada do paper doll é redesenhada
## em duas partes, em faixas de pixels inteiros:
##  - tronco: quadro de conjuração, com os braços à frente segurando a rédea;
##  - pernas: pose parada, dobradas de perfil e abertas de frente e de costas.
## Assim qualquer armadura, calça ou cabelo do jogo já serve montado. Armas e
## escudo ficam guardados: não há combate em cima da montaria.
##
## A altura da sela muda a cada quadro (MountSprite.seat), então o cavaleiro
## acompanha o lombo.

signal gait_frame(frame: int, frames: int)

const HIP := 35            # linha do quadril no quadro de 64 px
const SOLE := 48           # primeira linha abaixo da sola
const HALF := 32
## Quadro do `spellcast` que segura a rédea, por direção (cima, esq, baixo, dir).
const REIN_FRAME := [1, 6, 1, 6]
## Perna de perfil: [linha de origem, avanço]. Joelho à frente, pé recuado.
const LEG_SIDE := [[35, 0], [36, 1], [37, 2], [38, 3], [39, 4], [41, 4], [42, 4], [43, 3], [44, 3], [45, 2], [46, 2], [47, 2]]
## Perna de frente e de costas: [linha de origem, abertura extra].
const LEG_FRONT := [[35, 0], [36, 1], [38, 2], [39, 3], [41, 3], [42, 3], [43, 3], [44, 3], [45, 3], [46, 3], [47, 3]]
## Colunas das pernas: deixa de fora as mãos caídas ao lado do corpo.
const LEG_SPAN := 9
## Pixels percorridos por ciclo do galope.
const STRIDE := 104.0
const MIN_FPS := 12.0

var mount_id := ""
var _below: MountSprite     # animal desenhado antes do tronco
var _above: MountSprite     # ou depois dele (cabeça do animal na frente)
var _torso := Node2D.new()
var _legs := Node2D.new()
var _row := MountSprite.ROW_DOWN
var _frame := 0
var _time := 0.0

func setup(id: String) -> void:
	mount_id = id
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_below = MountSprite.new()
	_above = MountSprite.new()
	_above.shadow = false
	for n: Node2D in [_below, _torso, _above, _legs]:
		add_child(n)
	for m: MountSprite in [_below, _above]:
		m.setup(id)
		m.set_process(false)

## Refaz as camadas do cavaleiro (`layers` do CharacterVisual).
func dress(layers: Array) -> void:
	for part: Node2D in [_torso, _legs]:
		for c in part.get_children():
			part.remove_child(c)
			c.queue_free()
		for l: Dictionary in layers:
			if l.has("held") or l.get("back", false):
				continue
			var item := Node2D.new()
			item.material = (l["sprite"] as Sprite2D).material
			item.draw.connect(_draw_part.bind(item, l, part == _torso))
			part.add_child(item)
	_refresh(true)

func advance(delta: float, row: int, velocity: Vector2) -> void:
	var speed := velocity.length()
	var before := _frame
	if speed > 5.0:
		var fps := maxf(MIN_FPS, speed / STRIDE * MountSprite.FRAMES)
		_time += delta * fps
		_frame = 1 + int(_time) % MountSprite.FRAMES
	else:
		_frame = 0
		_time = 0.0
	var turned := row != _row
	_row = row
	if turned or before != _frame:
		_refresh(turned)
		if _frame > 0 and before != _frame:
			gait_frame.emit(_frame, MountSprite.FRAMES + 1)

## Subida do quadril em relação ao personagem a pé (px, negativo = mais alto).
func lift() -> float:
	return _below.seat().y - (MountSprite.FOOT_Y - (SOLE - HIP))

func _refresh(all: bool) -> void:
	var head_first: bool = _below.art.behind and _row == MountSprite.ROW_DOWN
	for m: MountSprite in [_below, _above]:
		m.pose(_row, _frame, _frame > 0)
	_below.self_modulate.a = 0.0 if head_first else 1.0
	_below.visible = not head_first
	_above.visible = head_first
	_above.shadow = head_first
	var at := _below.seat()
	_torso.position = at
	_legs.position = at
	if all:
		for part in [_torso, _legs]:
			for c: Node2D in part.get_children():
				c.queue_redraw()

## Uma camada, com o quadril na origem.
func _draw_part(item: Node2D, layer: Dictionary, torso: bool) -> void:
	var anims: Dictionary = layer.anims
	if not anims.has("walk"):
		return
	var info: Array = anims.walk
	var col := 0
	if torso and anims.has("spellcast"):
		info = anims.spellcast
		col = mini(REIN_FRAME[_row], int(info[3]) - 1)
	var size := float(info[2])
	var pad := (size - 64.0) / 2.0
	var row := mini(_row, int(info[4]) - 1)
	var from := Vector2(float(info[0]) + col * size + pad, float(info[1]) + row * size + pad)
	var tex: Texture2D = layer.tex
	var strip := func(x: float, y: float, w: float, h: float, to: Vector2) -> void:
		item.draw_texture_rect_region(tex, Rect2(to, Vector2(w, h)), Rect2(from + Vector2(x, y), Vector2(w, h)))
	if torso:
		strip.call(-pad, -pad, size, HIP + pad, Vector2(-HALF - pad, -HIP - pad))
		return
	var side := _row == MountSprite.ROW_LEFT or _row == MountSprite.ROW_RIGHT
	if side:
		var way := 1.0 if _row == MountSprite.ROW_RIGHT else -1.0
		for i in LEG_SIDE.size():
			strip.call(0.0, LEG_SIDE[i][0], 64.0, 1.0, Vector2(-HALF + LEG_SIDE[i][1] * way, i))
		return
	var wide := float(_below.art.flank) - 5.0
	for i in LEG_FRONT.size():
		var open: float = minf(wide, LEG_FRONT[i][1] + wide - 3.0)
		strip.call(HALF - LEG_SPAN, LEG_FRONT[i][0], LEG_SPAN, 1.0, Vector2(-LEG_SPAN - open, i))
		strip.call(HALF, LEG_FRONT[i][0], LEG_SPAN, 1.0, Vector2(open, i))
