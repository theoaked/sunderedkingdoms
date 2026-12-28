extends FinaleFight
## A ordem da guarda (cap. 29). A primeira fileira avança com os escudos
## juntos; a segunda contorna a mesa. Há dois jeitos de abrir os escudos:
## esperar diante do trono, onde só cabem dois de cada vez, quando a fileira
## avança; ou derrubar os guardas. O segundo existe porque a fileira pode
## fechar a porta do salão com o jogador do lado de fora.

const STEPS := [Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, -2)]
const GUARD := "final_guarda_palacio"
const GOLD := Color(1.0, 0.84, 0.3)
const ADVANCE := 6.5
const WARNING := 1.5
const HINT_EVERY := 5.0

var _next := 2.0
var _flank := 5.0
var _hint := 0.0
## A fileira desta fase caiu: os escudos ficam abertos até a próxima.
var _fallen := false

func phases() -> Array: return [0.66, 0.33]

func steps() -> Array:
	return STEPS.map(func(o: Vector2i) -> Vector2i: return center + o)

func on_start() -> void:
	_marks.draw.connect(_draw_steps)
	boss.stats.avoided.connect(_on_blocked)
	shield(true)
	_row(2, 1)
	say(Lang.t("Os escudos se fecham! Vá às casas douradas ou derrube os guardas."))

func on_phase(n: int) -> void:
	shield(true)
	_next = 1.5
	# A segunda fileira contorna a mesa.
	_row(3, -1)
	say(Lang.t("A segunda fileira contorna a mesa!") if n == 1 else Lang.t("Restam poucos. Eles fecham os escudos outra vez!"))

func _row(side: int, y: int) -> void:
	_fallen = false
	for x: int in [-side, side]:
		summon(GUARD, 1, {"cell": center + Vector2i(x, y)})

func on_tick(delta: float) -> void:
	_hint -= delta
	if is_shielded() and alive() == 0:
		shield(false)
		if not _fallen:
			_fallen = true
			say(Lang.t("A fileira caiu, e o escudo dele se abre. Ataque!"))
	_next -= delta
	if _next <= 0.0 and is_shielded():
		_next = ADVANCE
		_advance()
	_flank -= delta
	if _flank <= 0.0:
		_flank = 7.0
		# Estocada de lança, em linha.
		warn(line(boss_cell(), player_cell()), 1.0, 1.2)

## A fileira varre o salão. Só as casas diante do trono ficam de fora.
func _advance() -> void:
	var safe := steps()
	var cells: Array = []
	for y in range(center.y - 4, center.y + 1):
		for x in range(center.x - 5, center.x + 6):
			if not Vector2i(x, y) in safe:
				cells.append(Vector2i(x, y))
	warn(safe, WARNING, 0.0, {"color": GOLD, "landed": _on_steps})
	warn(cells, WARNING, 1.5)

func _on_steps(held: bool) -> void:
	if not held or not is_shielded():
		return
	move_boss(center + Vector2i(0, -1))
	stun(2.0)
	expose(9.0)
	say(Lang.t("Dois de cada vez, e os escudos se abrem. Ataque!"))

## Golpe no chefe com o escudo fechado: lembra o que fazer.
func _on_blocked(_source: Node) -> void:
	if _over or _hint > 0.0:
		return
	_hint = HINT_EVERY
	say(Lang.t("O escudo segura o golpe. Use as casas douradas ou derrube os guardas."))

## As casas seguras ficam marcadas o tempo todo enquanto o escudo está fechado.
func _draw_steps() -> void:
	if _over or not is_shielded():
		return
	var glow := 0.5 + 0.5 * sin(time * 4.0)
	for c: Vector2i in steps():
		var r := Rect2(Vector2(c * Grid.TILE), Vector2(Grid.TILE, Grid.TILE)).grow(-2.0)
		_marks.draw_rect(r, Color(GOLD, 0.22 + 0.2 * glow))
		_marks.draw_rect(r, GOLD, false, 2.0)

func auto_play(p: Node2D) -> void:
	if is_shielded() and not player_cell() in steps():
		p._mover.teleport(Grid.cell_to_world(steps()[1]))
