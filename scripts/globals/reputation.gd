extends Node
## Cada sede usa o ID do responsável por suas missões. O diário é a fonte
## da reputação, inclusive ao carregar partidas anteriores ou trocar de slot.
const CITIES := {
	"bastiao": "Bastião do Carvalho",
	"altarrubra": "Altarrubra",
	"porto_bruma": "Porto da Bruma",
	"solmorto": "Solmorto",
	"fortefrio": "Fortefrio",
}
const COURT := ["Visitante", "Aliado", "Campeão"]
const GUILD := ["Aspirante", "Membro", "Veterano"]

func factions() -> Array[String]:
	var ids: Array[String] = []
	for city: String in CITIES:
		ids.append("court_" + city)
		ids.append("market_guilda_" + city)
	return ids

func title(id: String) -> String:
	if id.begins_with("court_"):
		return CITIES[id.trim_prefix("court_")]
	return "Guilda · " + String(CITIES[id.trim_prefix("market_guilda_")])

func quest_ids(id: String) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(DialogueDB.get_dialogue(id).contracts)
	return ids

func faction_for_quest(quest_id: String) -> String:
	var giver := String(QuestDB.get_quest(quest_id).get("giver_npc_id", ""))
	return giver if giver in factions() and quest_id in quest_ids(giver) else ""

func rank(id: String) -> int:
	var level := 0
	for quest in quest_ids(id):
		if QuestLog.get_status(quest) == QuestLog.Status.COMPLETED:
			level += 1
	return level

func rank_name(id: String, level: int) -> String:
	return COURT[level] if id.begins_with("court_") else GUILD[level]

func stock(id: String) -> Array:
	return ShopDB.rank_catalog(id)
