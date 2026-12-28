extends FinaleFight
## A ordem da guarda (cap. 29). A primeira fileira avança com os escudos
## juntos; a segunda contorna a mesa. Nos degraus do trono só cabem dois de
## cada vez: quem espera ali quando a fileira avança faz os escudos se
## abrirem.

const STEPS := [Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, -2)]
const GUARD := "final_guarda_palacio"
const GOLD := Color(1.0, 0.84, 0.3)
const ADVANCE := 6.5
const WARNING := 1.5

var _next := 2.0
var _flank := 5.0
var _broke := 0

func phases() -> Array: return [0.66, 0.33]

func steps() -> Array:
	return STEPS.map(func(o: Vector2i) -> Vector2i: return center + o)

func on_start() -> void:
	shield(true)
	summon(GUARD, 1, {"cell": center + Vector2i(-2, 1)})
	summon(GUARD, 1, {"cell": center + Vector2i(2, 1)})
	say(Lang.t("Os escudos se fecham. Recue até os degraus do trono!"))

func on_phase(n: int) -> void:
	shield(true)
	_next = 1.5
	# A segunda fileira contorna a mesa.
	summon(GUARD, 1, {"cell": center + Vector2i(-4, -1)})
	summon(GUARD, 1, {"cell": center + Vector2i(4, -1)})
	say(Lang.t("A segunda fileira contorna a mesa!") if n == 1 else Lang.t("Restam poucos. Eles fecham os escudos outra vez!"))

func on_tick(delta: float) -> void:
	_next -= delta
	if _next <= 0.0 and is_shielded():
		_next = ADVANCE
		_advance()
	_flank -= delta
	if _flank <= 0.0:
		_flank = 7.0
		# Estocada de lança, em linha.
		warn(line(boss_cell(), player_cell()), 1.0, 1.2)

## A fileira varre o salão. Só os degraus ficam de fora.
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
	_broke += 1
	move_boss(center + Vector2i(0, -1))
	stun(2.0)
	expose(9.0)
	say(Lang.t("Dois de cada vez, e os escudos se abrem. Ataque!"))

func auto_play(p: Node2D) -> void:
	if is_shielded() and not player_cell() in steps():
		p._mover.teleport(Grid.cell_to_world(steps()[1]))
