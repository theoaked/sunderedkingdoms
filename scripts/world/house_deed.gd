class_name HouseDeed
extends RefCounted
## Escritura das casas: a opção na conversa de quem governa a cidade, a
## página de compra (ver "Página por código" em dialogue_panel.gd) e o
## texto da placa. As falas ficam em data/dialogues/casas.json.

const LEADERS := {"bastiao": "Rei Aldren", "altarrubra": "Rainha Dahlia", "porto_bruma": "Rainha Ondine", "solmorto": "Rei Nadir", "fortefrio": "Rainha Astrid"}
const CITY_NAMES := {"bastiao": "Bastião do Carvalho", "altarrubra": "Altarrubra", "porto_bruma": "Porto da Bruma", "solmorto": "Solmorto", "fortefrio": "Fortefrio"}
const COMPASS := ["a leste", "a sudeste", "ao sul", "a sudoeste", "a oeste", "a noroeste", "ao norte", "a nordeste"]

## 12000 -> "12.000".
static func money(value: int) -> String:
	var text := str(value)
	var out := ""
	for i in text.length():
		if i > 0 and (text.length() - i) % 3 == 0:
			out += "."
		out += text[i]
	return out

## Põe a escritura entre as opções da conversa, antes da despedida.
static func add_offer(city: String, data: Dictionary) -> Dictionary:
	if Housing.house(city).is_empty():
		return data
	var label := "Falar da minha casa" if Housing.owns(city) else "Comprar a casa · %s de ouro" % money(Housing.price(city))
	var out := data.duplicate()
	out.choices = data.choices.duplicate()
	out.choices.insert(maxi(0, out.choices.size() - 1), {"label": label, "action": "goto", "next": "deed_" + city})
	return out

static func page(npc: NPC) -> Dictionary:
	var city := npc.npc_id.trim_prefix("court_")
	var texts := DialogueDB.get_dialogue("deed_" + city)
	var back := {"label": "Voltar.", "action": "goto", "next": npc.dialogue_id}
	var leave := {"label": "Até logo.", "action": "close"}
	var where := where_text(city, npc.global_position)
	if Housing.owns(city):
		return {"lines": [texts.owned, where,
			"Compre a mobília na carpintaria da cidade e leve na mochila. Dentro de casa, aperte E ou A longe dos móveis para decorar."],
			"choices": [back, leave]}
	var missing := missing_quests(city)
	if not missing.is_empty():
		return {"lines": [texts.refusal, "Antes, conclua para a corte: %s." % " e ".join(missing.map(func(q): return "[b]%s[/b]" % q))],
			"choices": [back, leave]}
	var price := Housing.price(city)
	var gold: int = Housing.gold()
	var lines: Array = [texts.offer, where, "A escritura custa [b]%s[/b] de ouro. Você tem %s." % [money(price), money(gold)]]
	if gold < price:
		lines.append("Faltam %s de ouro." % money(price - gold))
		return {"lines": lines, "choices": [back, leave]}
	return {"lines": lines, "choices": [
		{"label": "Assinar a escritura por %s de ouro" % money(price), "action": "page", "arg": "buy"}, back, leave]}

static func choose(npc: NPC, arg: Variant) -> bool:
	var city := npc.npc_id.trim_prefix("court_")
	if arg != "buy" or not Housing.buy(city):
		return false
	EventBus.toast_requested.emit("A casa em %s é sua!" % CITY_NAMES[city])
	return true

static func missing_quests(city: String) -> Array:
	return Housing.required_quests(city).filter(func(id): return QuestLog.get_status_string(id) != "completed") \
		.map(func(id): return QuestDB.get_quest(id).name)

## "A casa fica ao sul daqui, a uns 40 passos."
static func where_text(city: String, from: Vector2) -> String:
	var delta := Grid.cell_to_world(Housing.house(city).door) - from
	var dir: String = COMPASS[posmod(roundi(delta.angle() / (PI / 4)), 8)]
	return "A casa fica %s daqui, a uns %d passos. Procure a placa ao lado da porta." % [dir, roundi(delta.length() / Grid.TILE / 5.0) * 5]

static func sign_text(city: String) -> String:
	if Housing.owns(city):
		return "Sua casa em %s\nDono: %s" % [CITY_NAMES[city], PlayerClassDB.archetype_name(GameState.player_class)]
	var text := "Casa à venda · %s de ouro\n" % money(Housing.price(city))
	if city == "altarrubra" and not Story.has_queen():
		return text + "O regente não assina escrituras.\nVolte quando houver quem jure pela cidade."
	var missing := missing_quests(city)
	if missing.is_empty():
		return text + "Escritura com %s, na corte" % LEADERS[city]
	return text + "Exige as missões de %s:\n%s" % [LEADERS[city], " e ".join(missing)]
