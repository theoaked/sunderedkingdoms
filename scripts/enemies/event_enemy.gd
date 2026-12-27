extends Enemy
## Inimigo dos encontros ao acaso (scripts/world/road_event.gd). Luta como
## qualquer outro; só o ouro acompanha o nível em que ele apareceu, para um
## assaltante de nível 3 não carregar a bolsa de um de nível 20.

func roll_loot() -> Array:
	var out := super()
	var scale_gold := clampf(float(level) / float(base_level), 0.15, 1.6)
	for entry: Dictionary in out:
		if entry.item_id == "gold_coin":
			entry.count = maxi(1, roundi(int(entry.count) * scale_gold))
	return out
