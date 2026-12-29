extends Node
## Cada sede usa o ID do responsável por suas missões. O diário é a fonte
## da reputação, inclusive ao carregar partidas anteriores ou trocar de slot.
static var CITIES := Lang.dict({
	"bastiao": "Bastião do Carvalho",
	"altarrubra": "Altarrubra",
	"porto_bruma": "Porto da Bruma",
	"solmorto": "Solmorto",
	"fortefrio": "Fortefrio",
})
static var COURT := Lang.list(["Visitante", "Aliado", "Campeão", "Protetor", "Conselheiro", "Guardião", "Herói"])
static var GUILD := Lang.list(["Aspirante", "Membro", "Veterano", "Batedor", "Capitão", "Mestre", "Grão-mestre"])
## Cada posto abre uma peça no intendente. Do terceiro em diante vem também um
## privilégio na cidade. Posto -> texto da aba Ranks.
static var COURT_PERKS := Lang.dict({
	3: "5% de desconto na cidade, no tesouro e no arsenal",
	4: "Quarto de graça na estalagem",
	5: "10% de desconto na cidade, no tesouro e no arsenal",
	6: "15% de desconto na cidade, no tesouro e no arsenal",
})
static var GUILD_PERKS := Lang.dict({
	3: "Contratos do dia pagam 15% a mais",
	4: "Um quarto contrato por dia",
	5: "Contratos do dia pagam 30% a mais",
	6: "Um quinto contrato por dia, com 50% a mais em todos",
})
const HERO_QUESTS := ["trono_8", "trono_memoria"]
## Lojas da praça antiga, sem o nome da cidade no id.
const SHOP_CITIES := {"general_store": "bastiao", "blacksmith_shop": "bastiao", "healer_shop": "bastiao", "mage_shop": "bastiao"}

var _quartermasters := {}

func factions() -> Array[String]:
	var ids: Array[String] = []
	for city: String in CITIES:
		ids.append("court_" + city)
		ids.append("market_guilda_" + city)
	return ids

func title(id: String) -> String:
	if id.begins_with("court_"):
		return CITIES[id.trim_prefix("court_")]
	return Lang.t("Guilda · ") + String(CITIES[id.trim_prefix("market_guilda_")])

## Quem vende as peças da sede (`quartermaster` em data/world_layout.json).
func quartermaster(id: String) -> String:
	if _quartermasters.is_empty():
		for people: Variant in Lang.json("res://data/world_layout.json", false).npcs.values():
			if people is Array:
				for person: Dictionary in people:
					if person.has("quartermaster"):
						_quartermasters[person.id] = Lang.t(person.quartermaster)
	return _quartermasters.get(id, "")

func quest_ids(id: String) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(DialogueDB.base(id).contracts)
	return ids

func faction_for_quest(quest_id: String) -> String:
	var giver := String(QuestDB.get_quest(quest_id).get("giver_npc_id", ""))
	return giver if giver in factions() and quest_id in quest_ids(giver) else ""

func rank(id: String) -> int:
	# Herói de Altarrubra: devolver o trono vale o posto máximo. Em saves
	# anteriores ao trono vazio, vale ouvir a história de Dahlia.
	if id == "court_altarrubra" and HERO_QUESTS.any(func(q: String) -> bool: return QuestLog.get_status(q) == QuestLog.Status.COMPLETED):
		return 6
	var level := 0
	for quest in quest_ids(id):
		if QuestLog.get_status(quest) == QuestLog.Status.COMPLETED:
			level += 1
	return level

func perk_text(id: String, level: int) -> String:
	return (COURT_PERKS if id.begins_with("court_") else GUILD_PERKS).get(level, "")

func discount(city: String) -> float:
	var level := rank("court_" + city)
	return 0.15 if level >= 6 else (0.10 if level >= 5 else (0.05 if level >= 3 else 0.0))

func free_room(city: String) -> bool:
	return CITIES.has(city) and rank("court_" + city) >= 4

func contract_bonus(city: String) -> float:
	var level := rank("market_guilda_" + city)
	return 1.5 if level >= 6 else (1.3 if level >= 5 else (1.15 if level >= 3 else 1.0))

func contract_slots(city: String) -> int:
	var level := rank("market_guilda_" + city)
	return 5 if level >= 6 else (4 if level >= 4 else 3)

## Cidade dona da loja ("" para vilas, intendentes e viajantes).
func city_of_shop(shop_id: String) -> String:
	if shop_id.begins_with("rank_") or shop_id.begins_with(Inn.TRADER_PREFIX):
		return ""
	for city: String in CITIES:
		if shop_id.ends_with(city) or shop_id.begins_with(city.get_slice("_", 0) + "_"):
			return city
	return SHOP_CITIES.get(shop_id, "")

func rank_name(id: String, level: int) -> String:
	return COURT[level] if id.begins_with("court_") else GUILD[level]

func stock(id: String) -> Array:
	return ShopDB.rank_catalog(id)

## O que o posto traz, para o aviso de promoção: a peça e, se houver, o
## privilégio.
func promotion_text(id: String, level: int) -> String:
	var lines: Array[String] = []
	for entry: Dictionary in stock(id):
		if int(entry.rank) == level:
			lines.append(Lang.t("Peça nova: ") + String(ItemDB.get_item(entry.item_id).name))
	var perk := perk_text(id, level)
	if not perk.is_empty():
		lines.append(perk)
	# Numa linha só: o aviso divide o alto da tela com a faixa de nível.
	return "  ·  ".join(lines)
