extends RefCounted
## Coordenadas partilhadas entre o gerador de colisões e o relevo.
const KAELOR := Vector2i(405, -80)
const NINE := Vector2i(251, -53)
const SHRINE_SOLIDS := [
	Vector2i(-1,-2), Vector2i(0,-2), # mesa
	Vector2i(-2,-3), Vector2i(1,-3), # estandartes
	Vector2i(-4,-1), Vector2i(3,-1), Vector2i(-3,0), Vector2i(2,0),
]
const TEMPLE_SOLIDS := [Vector2i(5,1), Vector2i(6,1), Vector2i(4,9), Vector2i(7,9)]
