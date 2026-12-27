extends "res://tools/check_quest_content.gd"
## Joga todas as fichas de data/contracts.json do aceite ao pagamento.
## Godot --headless --path . --script res://tools/check_contracts.gd -- --save-path=<pasta temporária>/

func _files() -> Array:
	return []

func _check_data(_ids: Array) -> void:
	pass

func _in_order(_ids: Array) -> Array:
	return ["contratos"]

func _play(_id: String) -> void:
	var script: Script = load("res://scripts/npcs/contracts.gd")
	var inv := player.get_node("Inventory")
	for city: String in script.data():
		_expect(script.offers(city, 3) == script.offers(city, 3), city + ": sorteio estável no dia")
		await _talk("market_guilda_" + city)
		_expect(await _press("Contratos do dia"), city + ": quadro")
		await _close()
		var cards: Dictionary = script.data()[city].cards
		for kind: String in cards:
			for n: int in cards[kind].size():
				var id := "contract_%s_0_%s_%d" % [city, kind, n]
				db.register(id, script.build(city, {"id": id, "kind": kind, "card": cards[kind][n]}))
				_expect(log_.start_quest(id), id + ": aceite")
				var step: Dictionary = log_.objective(id)
				await _step(id, step, id)
				await _close()
				if not _expect(log_.get_status(id) == 2 or step.type == "collect", id + ": objetivo cumprido"):
					log_._state.erase(id)
					continue
				var gold: int = inv.gold
				await _talk("market_guilda_" + city)
				_expect(await _press("Concluir: "), "%s: entrega (%s)" % [id, _labels()])
				_expect(await _press("Receber"), id + ": pagamento")
				_expect(inv.gold > gold, id + ": ouro")
				await _close()
