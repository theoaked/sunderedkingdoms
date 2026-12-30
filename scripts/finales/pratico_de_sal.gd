extends FinaleFight
## O Prático de Sal (Tribunal da Baixa-Mar, cap. 41). Uma farda vazia presa ao
## feixe da lente do palácio.
##
## Com luz: escudo de sal. Dois fachos saem dos cantos e se cruzam; o cruzamento
## queima quem estiver nele e libera a lente. Cobrir a lente apaga a sala.
## No escuro: a farda para, sem escudo, no fim de uma linha de boias. As ondas
## cobrem a sala toda menos as boias. Cada crosta quebrada (2/3 e 1/3 da vida)
## traz a luz de volta e o apito chama um náufrago.

const LAMPS := [Vector2i(21, 2), Vector2i(39, 2)]
const LENS := Vector2i(30, 3)
const DARK_TIME := 10.0
const BEAM_EVERY := 5.0
const AMBER := Color(1.0, 0.78, 0.25)
const WAVE := Color(0.35, 0.75, 1.0)
static var CRIES := Lang.list(["A primeira crosta cai. Por baixo da manga não há braço.", "Falta uma manga. O apito chama de novo."])

var lens: QuestPoint
var dark := false
var _next := 1.5
var _path: Array = []
var _buoys: Array = []
var _beams: Array = []
var _glow := 0.0
var _night := Polygon2D.new()
var _front := Node2D.new()

func phases() -> Array: return [0.66, 0.33]

func on_start() -> void:
	var r := Rect2(arena.position * Grid.TILE, arena.size * Grid.TILE)
	_night.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	_night.color = Color(0.02, 0.05, 0.13, 0.0)
	_night.z_index = 5
	add_child(_night)
	_front.z_index = 6
	_front.draw.connect(_draw_front)
	add_child(_front)
	lens = add_point(LENS, "porto_lens", Lang.t("Cobrir a lente"), Lang.t("Lente do palácio"), _cover)
	lens.hide_prompt(true)
	shield(true)
	say(Lang.t("A farda não tem rosto. Quando os fachos se cruzarem, cubra a lente."))

func on_tick(delta: float) -> void:
	_night.color.a = move_toward(_night.color.a, 0.5 if dark else 0.0, delta * 1.6)
	_glow = maxf(0.0, _glow - delta)
	_next -= delta
	if _next <= 0.0:
		if dark:
			_wave()
		else:
			_cross()
	_front.queue_redraw()

## Os fachos miram onde o jogador está. Depois do cruzamento a lente fica
## livre até alguém cobri-la.
func _cross() -> void:
	_next = BEAM_EVERY - phase * 0.4
	var at := player_cell()
	_beams = []
	var cells := {}
	for lamp: Vector2i in LAMPS:
		var end := _reach(lamp, at)
		_beams.append([lamp, end])
		for c: Vector2i in line(lamp, end):
			cells[c] = true
	for c: Vector2i in disc(at, 1.5):
		cells[c] = true
	_glow = 1.4
	warn(cells.keys(), 1.4, 0.8, {"color": AMBER, "landed": func(_hit: bool) -> void:
		if not dark:
			lens.hide_prompt(false)
			_glow = 0.5})
	if phase >= 1:
		warn(disc(Vector2i(randi_range(23, 37), randi_range(5, 11)), 1.5), 1.8, 0.9)

## Até a parede do outro lado, passando pelo alvo.
func _reach(from: Vector2i, through: Vector2i) -> Vector2i:
	var way := Vector2(through - from)
	if way.length() < 0.5:
		return through
	way = way.normalized()
	var p := Vector2(from)
	while arena.has_point(Vector2i((p + way).round())):
		p += way
	return Vector2i(p.round())

func _cover(_p: QuestPoint) -> void:
	dark = true
	_beams = []
	_marks.clear()
	var side := -1 if player_cell().x > center.x else 1
	var end := Vector2i(center.x + side * randi_range(3, 7), randi_range(8, 10))
	move_boss(end)
	end = boss_cell()
	var bend := Vector2i(end.x, 5)
	_path = line(LENS + Vector2i.DOWN, bend, 1) + line(bend, end, 1) + disc(end, 2.3)
	_buoys = []
	for c: Vector2i in line(LENS + Vector2i(0, 2), bend) + line(bend, end):
		if not c in _buoys and c != end and (c.x + c.y) % 2 == 0:
			_buoys.append(c)
	stun(DARK_TIME)
	expose(DARK_TIME)
	_next = 1.6
	say(Lang.t("Escuro. Siga as boias de cortiça e bata nas crostas das mangas."))

func _wave() -> void:
	_next = 3.6
	var cells: Array = []
	for y in range(arena.position.y, arena.end.y):
		for x in range(arena.position.x, arena.end.x):
			if not Vector2i(x, y) in _path:
				cells.append(Vector2i(x, y))
	warn(cells, 1.7, 0.7, {"color": WAVE})

## A luz volta quando o escuro acaba ou quando uma crosta quebra.
func on_shielded() -> void:
	if not dark:
		return
	dark = false
	_path = []
	_buoys = []
	_marks.clear()
	_stunned = 0.0
	boss.set_physics_process(true)
	lens.rearm()
	lens.hide_prompt(true)
	_next = 1.5

func on_phase(n: int) -> void:
	say(CRIES[n - 1])
	shield(true)
	move_boss(center)
	summon("porto_naufrago", 1, {"cell": LAMPS[n - 1] + Vector2i(2 if n == 1 else -2, 2), "level": 40, "name": Lang.t("Náufrago do apito")})

func auto_play(p: Node2D) -> void:
	if dark or not lens.can_interact():
		return
	p._mover.teleport(Grid.cell_to_world(Grid.nearest_free(LENS + Vector2i.DOWN, p)))
	lens.interact(p)

# ------------------------------------------------------------------ desenho

func _draw_front() -> void:
	if not dark:
		var power := clampf(_glow, 0.0, 1.0)
		for b: Array in _beams:
			var from := Vector2(b[0] * Grid.TILE) + Vector2(16, 6)
			var to := Vector2(b[1] * Grid.TILE) + Vector2(16, 16)
			var side := (to - from).normalized().orthogonal()
			_front.draw_colored_polygon(PackedVector2Array([from - side * 3, from + side * 3, to + side * 22, to - side * 22]), Color(AMBER, 0.26 * power))
		return
	for i in _buoys.size():
		var at := Vector2(_buoys[i] * Grid.TILE) + Vector2(16, 18 + sin(time * 3.0 + i) * 1.5)
		if i > 0:
			_front.draw_line(at, Vector2(_buoys[i - 1] * Grid.TILE) + Vector2(16, 18), Color(0.76, 0.63, 0.4, 0.7), 1.0)
		_front.draw_circle(at, 6.0, Color(0.16, 0.09, 0.05))
		_front.draw_circle(at, 5.0, Color(0.86, 0.66, 0.38))
		_front.draw_rect(Rect2(at - Vector2(5, 1), Vector2(10, 2)), Color(0.96, 0.94, 0.86))
	if is_instance_valid(boss):
		# Crostas que faltam, sobre as mangas.
		for i in 3 - phase:
			var at := boss.position + Vector2(-12 + i * 12, -34)
			_front.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(4, 0), at + Vector2(0, 5), at + Vector2(-4, 0)]), Color(0.92, 0.98, 0.95))
