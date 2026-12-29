class_name Contracts
extends RefCounted
## Contratos do dia: pedidos curtos e repetíveis de cada guilda. O sorteio
## depende só da cidade e do dia do jogo, então o quadro é o mesmo ao sair e
## voltar. Fichas em data/contracts.json. O contrato aceito vira uma missão
## comum do QuestLog (`QuestDB.register`) e vai inteiro no save.

const GIVER := "market_guilda_"
const PATH := "res://data/contracts.json"
## Contratos abertos ao mesmo tempo.
const LIMIT := 3
static var KINDS := Lang.dict({
	"hunt": "Caça", "gather": "Encomenda", "express": "Entrega urgente", "patrol": "Ronda", "wanted": "Procurado",
})
## Quanto cada tipo paga em relação à base da cidade.
const PAY := {"hunt": 1.0, "gather": 1.1, "express": 0.9, "patrol": 1.2, "wanted": 1.8}

static var _data: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		_data = Lang.json(PATH)
	return _data

static func city_of(npc_id: String) -> String:
	return npc_id.trim_prefix(GIVER)

## Os contratos de hoje: [{id, kind, card}]. Um de cada tipo.
static func offers(city: String, day := GameClock.day(), amount := Reputation.contract_slots(city)) -> Array:
	var cards: Dictionary = data()[city].cards
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [city, day])
	var kinds: Array = KINDS.keys()
	for i in range(kinds.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = swap
	var out: Array = []
	for i in amount:
		var pool: Array = cards[kinds[i]]
		out.append({"id": "contract_%s_%d_%s" % [city, day, kinds[i]], "kind": kinds[i], "card": pool[rng.randi_range(0, pool.size() - 1)]})
	return out

static func open_count() -> int:
	return QuestLog.get_active_ids().filter(func(id: String) -> bool: return id.begins_with("contract_")).size()

static func menu_label(npc_id: String) -> String:
	var left := offers(city_of(npc_id)).filter(func(o: Dictionary) -> bool: return not o.id in QuestLog.contracts_taken).size()
	return Lang.t("Contratos do dia (%d)") % left if left > 0 else Lang.t("Contratos do dia (nenhum até amanhã)")

static func board(npc_id: String) -> Dictionary:
	var city := city_of(npc_id)
	var lines: Array = [Lang.t("O quadro muda à meia-noite. Contratos entregues aqui: %d.") % int(QuestLog.contracts_done.get(city, 0))]
	var choices: Array = []
	if open_count() >= LIMIT:
		lines.append(Lang.t("Você já tem %d contratos abertos. Entregue ou abandone um pelo diário.") % LIMIT)
	for o: Dictionary in offers(city):
		if o.id in QuestLog.contracts_taken:
			continue
		var quest := build(city, o)
		choices.append({"label": Lang.t("%s — %d de ouro") % [quest.name, quest.reward.gold], "action": "quest", "do": "contract_info", "quest_id": o.id})
	if choices.is_empty():
		lines.append(Lang.t("Por hoje é só. Volte amanhã."))
	choices.append({"label": Lang.t("Voltar."), "action": "quest", "do": "root", "quest_id": ""})
	return {"lines": lines, "choices": choices}

static func info(npc_id: String, id: String) -> Dictionary:
	var quest := _find(npc_id, id)
	if quest.is_empty():
		return board(npc_id)
	var choices: Array = [{"label": Lang.t("Voltar ao quadro."), "action": "quest", "do": "contracts", "quest_id": ""}]
	if open_count() < LIMIT:
		choices.push_front({"label": Lang.t("Aceitar o contrato."), "action": "quest", "do": "contract", "quest_id": id})
	return {"lines": ["[b]%s[/b]\n%s" % [quest.name, quest.description],
		Lang.t("Paga %d de ouro e %d XP de base.") % [quest.reward.gold, quest.reward.xp]], "choices": choices}

static func _find(npc_id: String, id: String) -> Dictionary:
	for o: Dictionary in offers(city_of(npc_id)):
		if o.id == id and not id in QuestLog.contracts_taken:
			return build(city_of(npc_id), o)
	return {}

static func accept(npc_id: String, id: String) -> bool:
	var quest := _find(npc_id, id)
	if quest.is_empty() or open_count() >= LIMIT:
		return false
	var today := "_%d_" % GameClock.day()
	QuestLog.contracts_taken = QuestLog.contracts_taken.filter(func(t: String) -> bool: return t.contains(today))
	QuestLog.contracts_taken.append(id)
	QuestDB.register(id, quest)
	return QuestLog.start_quest(id)

## Contrato guardado num save, com os textos de hoje: o idioma ou os nomes
## podem ter mudado desde então. A paga combinada não muda.
static func refresh(id: String, saved: Dictionary) -> Dictionary:
	var parts := id.trim_prefix("contract_").rsplit("_", true, 2)
	if parts.size() == 3 and data().has(parts[0]):
		for o: Dictionary in offers(parts[0], int(parts[1]), KINDS.size()):
			if o.id != id:
				continue
			var quest := build(parts[0], o)
			var step: Dictionary = saved.get("steps", [{}])[0]
			if quest.steps[0].get("target", "") == step.get("target", "") and quest.steps[0].get("count", 0) == int(step.get("count", 0)):
				quest["reward"] = saved.get("reward", quest.reward)
				return quest
	return saved.duplicate(true)

## Missão completa a partir da ficha.
static func build(city: String, offer: Dictionary) -> Dictionary:
	var base: Dictionary = data()[city]
	var card: Dictionary = offer.card
	var step := {}
	var name := ""
	var text := ""
	match String(offer.kind):
		"hunt":
			var mob := String(MobDB.get_mob(card.mob).name)
			name = "%s: %s" % [KINDS.hunt, mob]
			text = Lang.t("Reduza o bando perto de %s. Meta: %d.") % [card.place, int(card.count)]
			step = {"type": "kill", "target": card.mob, "count": int(card.count)}
		"gather":
			var item := String(ItemDB.get_item(card.item).name)
			name = "%s: %s" % [KINDS.gather, item]
			text = Lang.t("%s precisa de %d× %s.") % [card.who, int(card.count), item]
			step = {"type": "collect", "target": card.item, "count": int(card.count)}
		"express":
			name = "%s: %s" % [KINDS.express, card.place]
			text = Lang.t("Leve um pacote lacrado a %s, em %s, em até %s. O relógio também corre durante a viagem.") % [
				card.target_name, card.place, QuestLog.duration_text(card.limit)]
			step = {"type": "talk", "target": card.target, "target_name": card.target_name, "text": Lang.t("Entregar o pacote a %s, em %s") % [card.target_name, card.place],
				"limit": int(card.limit), "late": Lang.t("o pacote chegou tarde"), "ask": Lang.t("Entregar o pacote da guilda"),
				"lines": [Lang.t("O selo está inteiro e dentro da hora. Diga à guilda que recebi.")], "reply": Lang.t("Até a próxima.")}
		"patrol":
			name = "%s: %s" % [KINDS.patrol, card.place]
			text = Lang.t("Passe pelos marcos de %s e acenda cada braseiro de vigia.") % card.place
			step = {"type": "use", "kind": "brazier", "verb": Lang.t("Acender"), "hold": 1.2, "text": Lang.t("Acender os braseiros de vigia"),
				"points": card.cells.map(func(c: Array) -> Dictionary: return {"cell": c, "label": Lang.t("Marco da ronda")})}
		"wanted":
			name = "%s: %s" % [KINDS.wanted, card.name]
			text = Lang.t("%s ronda %s. Vá preparado: não é uma criatura comum.") % [card.name, card.place]
			step = {"type": "bounty", "mob": card.mob, "name": card.name, "cell": card.cell, "power": float(card.get("power", 2.4))}
	var pay := float(PAY[offer.kind]) * Reputation.contract_bonus(city)
	return {
		"name": name, "description": text, "city": city, "giver_npc_id": GIVER + city, "return_to": QuestDB.get_quest(GIVER + city + "_3").return_to,
		"offer": [], "done": [Lang.t("Serviço conferido. A guilda paga na hora.")], "again": [Lang.t("Acontece. O cliente aceita esperar mais um pouco.")],
		"steps": [step], "reward": {"gold": roundi(float(base.gold) * pay / 5.0) * 5, "xp": roundi(float(base.xp) * pay / 10.0) * 10},
	}
