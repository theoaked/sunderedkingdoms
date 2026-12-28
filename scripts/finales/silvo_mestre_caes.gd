extends FinaleFight
## Whistler, o Mestre dos Cães (O Canil das Vozes, cap. 35). Do estrado, com os
## cães em volta, ele não se fere. Três postigos falam com a voz de Bea; a
## verdadeira sabe o que o cozinheiro queimou ontem (as maçãs). Fechar o que
## mente corta o reforço e obriga Whistler a descer para assobiar ele mesmo.

const HATCHES := [Vector2i(13, 7), Vector2i(18, 7), Vector2i(23, 7)]
static var WHERE := Lang.list(["da esquerda", "do meio", "da direita"])
const STAGE := Vector2i(18, 14)
static var TRUTH := Lang.list(["As maçãs!", "Queimou as maçãs."])
static var LIES := Lang.list(["O feijão!", "O arroz, de novo.", "Nada. Abra logo!", "As cebolas."])
const ANSWER := 9.0
const OPEN := 9.0
const RUN := 1.1

var _points: Array[QuestPoint] = []
var _signs: Array[Label] = []
var _liar := -1
var _last := -1
var _left := 0.0
var _hinted := false
var _pause := 2.5
var _closed := 0
var _whistle := 3.0
var _runs: Array = []
var _stays := false

func phases() -> Array: return [0.66, 0.33]

func on_start() -> void:
	_stays = Story.check("choice:canil_apitos:ficar")
	for i in HATCHES.size():
		var p := add_point(HATCHES[i], "b_hatch", Lang.t("Fechar o postigo"), Lang.t("Postigo ") + WHERE[i], _on_hatch.bind(i))
		p.settle(false)
		_points.append(p)
		var sign := Label.new()
		sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sign.add_theme_font_size_override("font_size", 22)
		sign.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
		sign.add_theme_color_override("font_outline_color", Color.BLACK)
		sign.add_theme_constant_override("outline_size", 7)
		sign.scale = Vector2(0.5, 0.5)
		sign.size = Vector2(320, 30)
		sign.position = Grid.cell_to_world(HATCHES[i]) + Vector2(-80, 20)
		sign.z_index = 5
		add_child(sign)
		_signs.append(sign)
	_climb()
	say(Lang.t("“Abram, sou eu, Bea!” A mesma voz, em três postigos. Uma delas mente."))

func _climb() -> void:
	shield(true)
	move_boss(STAGE)
	_pause = 1.5

func on_shielded() -> void:
	if time > 0.5:
		_climb()

## Machucado, volta para o estrado se ainda tem postigo para enganar.
func on_phase(n: int) -> void:
	if _closed <= n and not is_shielded():
		say(Lang.t("Whistler assobia e os cães abrem caminho até o estrado."))
		_climb()

# ------------------------------------------------------------------ postigos

func _ask() -> void:
	_liar = (_last + randi_range(1, 2)) % 3
	_last = _liar
	_left = ANSWER
	_hinted = false
	var truth := TRUTH.duplicate()
	truth.shuffle()
	for i in 3:
		_signs[i].text = "“%s”" % (LIES.pick_random() if i == _liar else truth.pop_back())
		_signs[i].modulate = Color.WHITE
		_points[i]._settled = false
		_points[i].add_to_group("interactable")
		_points[i].set_process(true)
		_points[i].rearm()
	say(Lang.t("“O que o cozinheiro queimou ontem?” Feche o postigo que errar a resposta."))

func _quiet() -> void:
	_liar = -1
	for i in 3:
		_signs[i].text = ""

func _on_hatch(_p: QuestPoint, i: int) -> void:
	if _liar < 0:
		return
	var right := i == _liar
	for k in 3:
		_points[k].settle(k == i)
	_quiet()
	if right:
		_closed += 1
		say(Lang.t("O postigo bate e o assobio engasga. Whistler desce para chamar ele mesmo."))
		if _closed >= 3:
			shield(false)
		else:
			expose(OPEN)
		boss.set_physics_process(true)
		_stunned = 0.0
		_whistle = 2.0
	else:
		say(Lang.t("Era a voz certa. Do outro lado, alguém solta um lobo."))
		_reinforce(1)

func _reinforce(count: int) -> void:
	_pause = 3.0
	for k in mini(count, 4 - alive()):
		summon("wolf", 1, {"cell": HATCHES[k * 2] + Vector2i(0, 1), "level": boss.level - 3, "name": Lang.t("Cão de Whistler"), "power": 0.7})

func _hint() -> void:
	_hinted = true
	_signs[_liar].modulate = Color(1.0, 0.6, 0.45)
	if _stays:
		say(Lang.t("Bea aponta o postigo %s: “Essa aí não sou eu!”") % WHERE[_liar])
	else:
		say(Lang.t("Os cães viram as orelhas para o postigo %s. É de lá que vem o assobio.") % WHERE[_liar])

func on_tick(delta: float) -> void:
	for r: Dictionary in _runs.duplicate():
		r.t += delta / 0.55
		if r.t >= 1.0:
			_runs.erase(r)
	queue_redraw()
	_whistle -= delta
	if _whistle <= 0.0:
		_whistle = 4.2 if is_shielded() else 3.2
		_call_dogs()
	if not is_shielded():
		return
	stun(0.3)
	if _liar < 0:
		_pause -= delta
		if _pause <= 0.0:
			_ask()
		return
	_left -= delta
	if not _hinted and _left <= ANSWER - 2.5:
		_hint()
	if _left <= 0.0:
		for p in _points:
			p.settle(false)
		_quiet()
		say(Lang.t("Ninguém fechou o postigo a tempo. Os lobos entram."))
		_reinforce(2)

## Uma fila de cães atravessa o pátio, avisada no chão.
func _call_dogs() -> void:
	var y := player_cell().y
	var right := randf() < 0.5
	var cells: Array = row(y)
	if _closed >= 2:
		cells += row(y + (1 if y < center.y else -1))
	warn(cells, RUN, 0.9, {"landed": func(_hit: bool) -> void: _runs.append({"y": y, "right": right, "t": 0.0})})

func on_end() -> void:
	_quiet()
	say(Lang.t("Whistler larga o apito. Os cães sentam, esperando a próxima ordem. Ela não vem."))

func _draw() -> void:
	# O estrado de onde ele manda, em tábuas.
	var deck := Rect2(Grid.cell_to_world(STAGE) - Vector2(80, 14), Vector2(160, 40))
	draw_rect(Rect2(deck.position + Vector2(0, 6), deck.size), Color(0.13, 0.08, 0.07, 0.8))
	draw_rect(deck, Color(0.42, 0.27, 0.17))
	for k in 5:
		draw_line(deck.position + Vector2(0, k * 8), deck.position + Vector2(deck.size.x, k * 8), Color(0.24, 0.15, 0.11), 1.0)
	draw_rect(deck, Color(0.16, 0.1, 0.09), false, 2.0)
	var sheet: Texture2D = load("res://assets/chars/pl_mob_wolf.png")
	for r: Dictionary in _runs:
		var from := float(arena.position.x * Grid.TILE)
		var to := float(arena.end.x * Grid.TILE)
		for k in 3:
			var t := clampf(float(r.t) - k * 0.12, 0.0, 1.0)
			var x := lerpf(from, to, t if r.right else 1.0 - t)
			var frame := int(time * 16.0 + k * 3) % 8 + 1
			draw_texture_rect_region(sheet, Rect2(x - 30, r.y * Grid.TILE - 24, 60, 60), Rect2(frame * 60, 180 if r.right else 60, 60, 60))
	if _liar >= 0 and _hinted:
		# Além do texto e da cor: a seta em cima do postigo que mente.
		var at := Grid.cell_to_world(HATCHES[_liar]) + Vector2(0, -34 + sin(time * 5.0) * 3.0)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-7, 0), at + Vector2(7, 0), at + Vector2(0, 10)]), Color(1.0, 0.75, 0.3))

# ------------------------------------------------------------------ teste

## Ouve as três respostas e fecha o postigo que errou.
func auto_play(p: Node2D) -> void:
	if _liar < 0:
		return
	for i in 3:
		if not _signs[i].text.contains(Lang.t("maçãs")):
			p._mover.teleport(Grid.cell_to_world(Grid.nearest_free(HATCHES[i] + Vector2i(0, 1), p)))
			_points[i].interact(p)
			return
