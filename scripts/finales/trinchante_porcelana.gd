extends FinaleFight
## O Trinchante de Porcelana (cap. 37). Cada prato servido o recompõe. Tire as
## três travessas na ordem gravada no forno (semear, guardar, repartir) e leve
## uma por uma à mesa dos criados: a couraça cai até a próxima fase. Exposto,
## ele ainda chama um prato para se remendar; quem o retira a tempo impede.

const ORDER := ["foice", "chave", "pão"]
static var NAMES := Lang.dict({"foice": "Travessa da foice", "chave": "Travessa da chave", "pão": "Travessa do pão partido"})
const SPOTS := [Vector2i(-7, -3), Vector2i(7, -3), Vector2i(-7, 2), Vector2i(7, 2), Vector2i(0, -4)]
const TABLE := Vector2i(0, 4)
const GOLD := Color(1.0, 0.84, 0.3)
const SERVED := 6.0

var _served := 0
var _carrying := ""
var _platters: Dictionary = {}
var _table: QuestPoint
var _dish: QuestPoint
var _cut := 3.0
var _call := 4.0

func phases() -> Array: return [0.66, 0.33]

func on_start() -> void:
	_table = add_point(center + TABLE, "seat", Lang.t("Servir"), Lang.t("Mesa dos criados"), _on_table)
	_lay()
	say(Lang.t("A couraça de louça se fecha. Tire as travessas na ordem gravada no forno!"))

func on_phase(_n: int) -> void:
	_drop(_dish)
	_dish = null
	_lay()
	summon("final_louca_viva", 1)
	say(Lang.t("Os cacos voltam ao lugar. A mesa foi posta de novo!"))

## Põe as três travessas em lugares sorteados.
func _lay() -> void:
	shield(true)
	_served = 0
	_carrying = ""
	for p: QuestPoint in _platters.values():
		_drop(p)
	_platters.clear()
	var spots := SPOTS.duplicate()
	spots.shuffle()
	for i in ORDER.size():
		_platters[ORDER[i]] = add_point(center + spots[i], "plates", Lang.t("Tirar da mesa"), NAMES[ORDER[i]], _on_platter.bind(ORDER[i]))

func _drop(p: Variant) -> void:
	if is_instance_valid(p):
		points.erase(p)
		p.queue_free()

func _on_platter(p: QuestPoint, what: String) -> void:
	if not _carrying.is_empty():
		say(Lang.t("Suas mãos estão ocupadas. Leve a travessa à mesa dos criados."))
		p.rearm()
	elif what != ORDER[_served]:
		say(Lang.t("Fora da ordem! Primeiro quem semeou, depois quem guardou, por último quem repartiu."))
		warn(disc(player_cell(), 2.2), 1.0, 0.8)
		p.rearm()
	else:
		_carrying = what
		say(Lang.t("%s nas mãos. Leve à mesa dos criados!") % NAMES[what])

func _on_table(p: QuestPoint) -> void:
	p.rearm()
	if _carrying.is_empty():
		say(Lang.t("A mesa dos criados está vazia. Traga uma travessa."))
		return
	_carrying = ""
	_served += 1
	if _served < ORDER.size():
		say(Lang.t("Servida. Faltam %d.") % (ORDER.size() - _served))
		return
	shield(false)
	stun(2.5)
	_call = 4.0
	say(Lang.t("A couraça se parte. Ataque!"))

func on_tick(delta: float) -> void:
	_cut -= delta
	if _cut <= 0.0:
		_cut = 4.5 - 0.5 * phase
		# O cutelo desce em linha; mais tarde, os cacos saltam em volta.
		warn(line(boss_cell(), player_cell(), 0), 1.0, 1.3)
		if phase >= 1:
			warn(ring(boss_cell(), 2.0, 3.6), 1.4, 0.9)
		if phase >= 2:
			warn(row(player_cell().y), 1.7, 1.1)
	if is_shielded():
		return
	_call -= delta
	if _call <= 0.0 and _dish == null:
		_call = 9.0
		_call_dish()

## Um prato sobe da cozinha: se ficar na mesa, o chefe se remenda.
func _call_dish() -> void:
	var at: Vector2i = center + SPOTS.pick_random()
	var dish := add_point(at, "cups", Lang.t("Retirar o prato"), Lang.t("Prato servido"), _on_dish)
	_dish = dish
	warn(disc(at, 1.0), SERVED, 0.0, {"color": GOLD, "landed": func(_hit: bool) -> void:
		if is_instance_valid(dish) and dish == _dish:
			_drop(dish)
			_dish = null
			boss.stats.heal(roundi(boss.stats.max_hp * 0.05))
			say(Lang.t("O prato foi servido. Ele se remenda!"))})
	say(Lang.t("Um prato sobe da cozinha. Retire antes que ele coma!"))

func _on_dish(p: QuestPoint) -> void:
	_drop(p)
	_dish = null
	say(Lang.t("Prato retirado."))

func on_end() -> void:
	say(Lang.t("O cutelo cai e racha o piso. Lá em cima, alguém larga uma travessa vazia."))

func auto_play(p: Node2D) -> void:
	var goal: QuestPoint = null
	if is_shielded():
		goal = _platters[ORDER[_served]] if _carrying.is_empty() else _table
	elif is_instance_valid(_dish):
		goal = _dish
	if goal and goal.can_interact():
		p._mover.teleport(Grid.cell_to_world(Grid.nearest_free(Grid.world_to_cell(goal.global_position), p)))
		goal.interact(p)
