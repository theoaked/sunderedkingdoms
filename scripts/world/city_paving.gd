extends RefCounted
## Planta comum das cinco cidades. Coordenadas relativas à praça, em células.
## O gerador pinta o chão transitável. O relevo acrescenta lajes e meios-fios.
const BOUNDS := Rect2i(-46, -38, 85, 74)
const INNER := Rect2i(-45, -37, 83, 72)
const PALACE := Rect2i(-43, -35, 23, 16)
const PLAZA := Rect2i(-11, -9, 23, 19)
const COURT := Rect2i(-43, -19, 23, 17)
const AVENUES := [Rect2i(-2, -37, 5, 72), Rect2i(-45, -2, 83, 5)]
# Ruas entre quarteirões. Nas fileiras que só distam duas células entre si,
# os dois passeios se encontram, formando uma travessa de pedestres.
const STREETS := [
	Rect2i(-19, -37, 3, 35), Rect2i(-19, -28, 57, 3),
	Rect2i(-45, -18, 59, 3), Rect2i(3, -15, 35, 2),
	Rect2i(-45, 15, 43, 3), Rect2i(-29, 3, 2, 32),
	Rect2i(-6, 15, 3, 20), Rect2i(-17, 3, 3, 15),
	Rect2i(3, 11, 35, 3), Rect2i(3, 20, 35, 2),
	Rect2i(-45, 30, 83, 3),
]
# Orlas contínuas. Fecham o intervalo entre fachadas sem invadir a faixa
# central quando a próxima construção tem tamanho ou recuo diferente.
const WALKS := [
	Rect2i(-16, -28, 53, 1), Rect2i(-16, -26, 53, 1),
	Rect2i(-16, -18, 30, 1), Rect2i(-16, -16, 30, 1),
	Rect2i(3, -15, 35, 2),
	Rect2i(-45, 15, 43, 1), Rect2i(-45, 17, 43, 1),
	Rect2i(3, 11, 35, 1), Rect2i(3, 13, 35, 1),
	Rect2i(3, 20, 35, 2), Rect2i(-45, 30, 83, 1),
	Rect2i(-45, 32, 83, 1),
	Rect2i(-20, -37, 1, 35), Rect2i(-16, -37, 1, 35),
	Rect2i(-29, 3, 2, 28), Rect2i(-17, 3, 1, 13),
	Rect2i(-15, 3, 1, 13), Rect2i(-7, 17, 1, 14),
	Rect2i(-3, 17, 1, 14), Rect2i(-44, -37, 1, 72),
	Rect2i(36, -37, 1, 72), Rect2i(-45, -36, 83, 1),
	Rect2i(-45, 33, 83, 1),
]

static func _fill(cells: Dictionary, rect: Rect2i, value: bool) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var p := Vector2i(x,y)
			if value:
				cells[p] = true
			else:
				cells.erase(p)

static func sidewalks(lots: Array[Rect2i]) -> Dictionary:
	var cells := {}
	for band: Rect2i in WALKS:
		_fill(cells, band, true)
	for rect in lots:
		_fill(cells, rect.grow(1).intersection(INNER), true)
	for rect in lots:
		_fill(cells, rect, false)
	# Não atravessar as ruas com uma faixa de lajes de outra quadra.
	for lane: Rect2i in [Rect2i(-15,-27,51,1), Rect2i(-15,-17,29,1),
			Rect2i(-43,16,41,1), Rect2i(3,12,33,1), Rect2i(-43,31,79,1)]:
		_fill(cells, lane, false)
	# Cinco células de avenida, três de passagem entre os dois passeios.
	for avenue: Rect2i in AVENUES:
		_fill(cells, avenue, true)
	_fill(cells, Rect2i(-45,-1,83,3), false)
	_fill(cells, Rect2i(-1,-37,3,72), false)
	_fill(cells, PLAZA, false)
	# O pátio começa depois da calçada em frente ao palácio.
	_fill(cells, COURT.grow_side(SIDE_TOP, -1), false)
	return cells

static func paving(lots: Array[Rect2i]) -> Dictionary:
	var cells := sidewalks(lots)
	for area: Rect2i in STREETS + AVENUES + [PLAZA, COURT]:
		_fill(cells, area, true)
	# Anel interno junto aos quatro muros.
	for row in [-37, 34]:
		_fill(cells, Rect2i(-45, row, 83, 1), true)
	for column in [-45, 37]:
		_fill(cells, Rect2i(column, -37, 1, 72), true)
	for rect in lots:
		_fill(cells, rect, false)
	return cells
