extends "res://tools/check_quest_content.gd"
## Só data/quests/trono.json: o trono vazio, do balde ao juramento, e a
## lembrança que Dália conta em saves anteriores a esta história.

func _play(id: String) -> void:
	if id == "trono_memoria":
		# Só existe em save antigo: Dália reina e o trono_* nunca foi jogado.
		for i in 8:
			log_._state.erase("trono_%d" % (i + 1))
	await super(id)
