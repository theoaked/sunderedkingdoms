extends FinaleFight
## O Escriba das Mil Bocas (Chancelaria Submersa). Ele repete a palavra sede e
## manda um pedido para uma das três mesas. Molhar o carimbo numa das bacias e
## marcar a mesa certa dissolve a fileira de cópias e expõe uma das três mãos
## que escrevem. Mão vencida não volta. Na última, são dois pedidos por vez.

const INK := Color(0.32, 0.36, 0.78)
const WATER := Color(0.45, 0.85, 1.0)
static var DESKS := Lang.list([["Cadastro", Vector2i(-5, -2)], ["Distribuição", Vector2i(0, 4)], ["Arquivo", Vector2i(5, -2)]])
const BASINS := [Vector2i(-5, 4), Vector2i(5, 4)]
const EXPOSED := 8.0
const WET := 14.0

var hands := 3
## Mesas chamadas, na ordem em que devem ser atendidas.
var calls: Array[int] = []
var wet := 0.0
var desks: Array[QuestPoint] = []
var basins: Array[QuestPoint] = []

var _next_call := 0.0
var _next_line := 2.5
var _last := -1
var _turn := 0
var _air := Node2D.new()
var _tags: Array[Label] = []

func phases() -> Array:
	return [0.66, 0.33]

func on_start() -> void:
	boss.modulate = Color(0.62, 0.66, 1.0)
	for d: Array in DESKS:
		var i := desks.size()
		desks.append(add_point(center + d[1], "sol_desk", Lang.t("Carimbar"), Lang.t("Mesa: ") + d[0], func(_p: QuestPoint) -> void: _stamp(i)))
	for b: Vector2i in BASINS:
		basins.append(add_point(center + b, "basin", Lang.t("Molhar o carimbo"), Lang.t("Água limpa"), _dip))
	_air.z_index = 3
	_air.draw.connect(_draw_air)
	add_child(_air)
	for i in 4:
		var tag := Label.new()
		tag.add_theme_font_size_override("font_size", 20)
		tag.add_theme_color_override("font_outline_color", Color.BLACK)
		tag.add_theme_constant_override("outline_size", 6)
		tag.scale = Vector2(0.5, 0.5)
		tag.size = Vector2(160, 30)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_air.add_child(tag)
		_tags.append(tag)
	_next_call = 2.0
	shield(true)
	say(Lang.t("O Escriba não levanta a cabeça. Atenda os pedidos: água limpa no carimbo, carimbo na mesa chamada."))

func on_phase(n: int) -> void:
	hands = 3 - n
	say([Lang.t("Uma das mãos larga a pena."), Lang.t("Resta uma mão. Ela escreve pelas três.")][n - 1])
	shield(true)

func on_shielded() -> void:
	calls.clear()
	_next_call = 1.4
	move_boss(center)
	boss.set_physics_process(false)

func on_exposed() -> void:
	boss.set_physics_process(true)

func on_end() -> void:
	calls.clear()
	wet = 0.0
	_air.hide()

func on_tick(delta: float) -> void:
	wet = maxf(0.0, wet - delta)
	if is_shielded() and calls.is_empty():
		_next_call -= delta
		if _next_call <= 0.0:
			_call()
	_next_line -= delta
	if _next_line <= 0.0:
		_write()
	_air.queue_redraw()

# ------------------------------------------------------------------ pedidos

func _call() -> void:
	var order := range(DESKS.size()).filter(func(i: int) -> bool: return i != _last)
	order.shuffle()
	calls.assign(order.slice(0, 2 if hands == 1 else 1))
	_last = calls[-1]
	say(Lang.t("“Sede. Sede. Sede.” Pedido para: %s.") % Lang.t(" e depois ").join(calls.map(func(i: int) -> String: return DESKS[i][0])))
	# A fileira espera diante da mesa chamada.
	var room := 5 - hands - alive()
	var desk: Vector2i = DESKS[calls[0]][1]
	var away := 1 if desk.y < 0 else -1
	for k in maxi(0, room):
		for e: Node2D in summon("copia_fila", 1, {"cell": center + desk + Vector2i(k % 3 - 1, away * (2 + floori(k / 3.0)))}):
			e.modulate = Color(0.42, 0.46, 0.95, 0.88)

func _dip(p: QuestPoint) -> void:
	p.rearm()
	wet = WET
	say(Lang.t("O carimbo está molhado de água limpa."))

func _stamp(i: int) -> void:
	desks[i].rearm()
	if calls.is_empty():
		say(Lang.t("Ninguém foi chamado nesta mesa."))
		return
	if wet <= 0.0:
		say(Lang.t("O carimbo está seco. Há água limpa nas bacias."))
		return
	wet = 0.0
	if i != calls[0]:
		say(Lang.t("Mesa errada. O tinteiro vira."))
		warn(disc(center + DESKS[i][1], 2.3), 0.9, 0.9, {"color": INK})
		return
	calls.pop_front()
	if not calls.is_empty():
		say(Lang.t("Atendido. Falta: %s.") % DESKS[calls[0]][0])
		return
	_dissolve()
	say(Lang.t("Pedido atendido. A fileira se desfaz e a mão fica à mostra."))
	expose(EXPOSED)

func _dissolve() -> void:
	for m: Variant in minions:
		if is_instance_valid(m) and not m._dying:
			VFX.spawn("boss_summon", m.global_position)
			Grid.release_all(m)
			m.queue_free()
	minions.clear()

# ------------------------------------------------------------------ tinta

## O texto corre pelo chão: linhas alternadas; depois, colunas; por fim, o
## borrão em volta da mesa dele.
func _write() -> void:
	_turn += 1
	_next_line = 3.4 if is_shielded() else 4.2
	var opts := {"color": INK}
	if hands <= 2 and _turn % 2 == 0:
		for x in range(arena.position.x + 1 + _turn / 2 % 3, arena.end.x - 1, 3):
			warn(column(x), 1.3, 0.8, opts)
	else:
		for y in range(arena.position.y + 1 + _turn % 3, arena.end.y - 1, 3):
			warn(row(y), 1.3, 0.8, opts)
	if hands == 1 and _turn % 3 == 0:
		warn(ring(boss_cell(), 1.5, 3.4), 1.6, 1.0, opts)

# ------------------------------------------------------------------ desenho

func _draw_air() -> void:
	for t in _tags:
		t.text = ""
	if not is_instance_valid(boss):
		return
	# Três mãos com penas em volta dele; as vencidas somem.
	for i in hands:
		var a := time * (0.9 if is_shielded() else 0.25) + TAU * i / 3.0
		var at := boss.position + Vector2(cos(a) * 34.0, sin(a) * 15.0 - 26.0)
		var tip := at + Vector2(sin(time * 9.0 + i) * 3.0, 9)
		_air.draw_line(at + Vector2(6, -14), tip, Color(0.94, 0.9, 0.78), 2.0)
		_air.draw_line(at + Vector2(6, -14), at + Vector2(3, -6), Color.WHITE, 3.0)
		_air.draw_circle(at, 4.5, Color(0.1, 0.09, 0.2))
		_air.draw_circle(at, 3.5, INK if is_shielded() else Color(0.85, 0.74, 0.6))
		for f in 3:
			_air.draw_line(at, at + Vector2(-4 + f * 3, 5), Color(0.1, 0.09, 0.2), 2.0)
		_air.draw_circle(tip, 1.5, Color(0.08, 0.07, 0.2))
	# A mesa chamada: coluna de água, número da vez e a palavra.
	for k in calls.size():
		var p := desks[calls[k]].position
		var glow := 0.35 + 0.2 * sin(time * 5.0)
		_air.draw_rect(Rect2(p + Vector2(-15, -58), Vector2(30, 72)), Color(WATER, glow * (0.6 if k == 0 else 0.25)))
		_air.draw_rect(Rect2(p + Vector2(-15, -58), Vector2(30, 72)), Color(WATER, 0.9), false, 1.0)
		_tag(k, p + Vector2(-40, -72), Lang.t("%d · SEDE") % (k + 1) if calls.size() > 1 else "SEDE", WATER)
	if not calls.is_empty():
		_tag(2, boss.position + Vector2(-40, -92), Lang.t("sede, sede, sede"), Color(0.8, 0.84, 1.0))
	# Carimbo molhado: gota sobre o jogador, com o tempo que resta.
	if wet > 0.0:
		var q := player().position + Vector2(0, -48)
		_air.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -8), q + Vector2(5, 1), q + Vector2(0, 5), q + Vector2(-5, 1)]), WATER)
		_air.draw_arc(q, 9.0, -PI / 2.0, -PI / 2.0 + TAU * wet / WET, 20, Color.WHITE, 1.5)

func _tag(i: int, at: Vector2, text: String, color: Color) -> void:
	_tags[i].position = at
	_tags[i].text = text
	_tags[i].add_theme_color_override("font_color", color)

# ------------------------------------------------------------------ teste

func auto_play(who: Node2D) -> void:
	if not is_shielded() or calls.is_empty():
		return
	var p := basins[0] if wet <= 0.0 else desks[calls[0]]
	who._mover.teleport(p.position)
	p.interact(who)
