extends Node
## Carrega data/quests.json e data/quests/*.json no boot. Cada missão tem
## `name`, `description`, `giver_npc_id`, `reward` (`gold`, `xp`, `items`,
## `by_choice`) e um `objective` único ou uma lista de `steps`. Tipos e campos
## das etapas: docs/desenvolvimento/conteudo/npcs-e-missoes.md ("Missões"). Aqui todas ganham `steps`,
## e `objective` é sempre a primeira. O estado fica no QuestLog.

const QUESTS_PATH := "res://data/quests.json"
const QUESTS_DIR := "res://data/quests"

var _quests: Dictionary = {}
## npc_id -> missões que ele oferece.
var _by_giver: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(QUESTS_PATH, FileAccess.READ)
	if f == null:
		push_error("QuestDB: não consegui abrir %s" % QUESTS_PATH)
		return
	var parsed = Lang.json(QUESTS_PATH)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("QuestDB: %s não é um JSON object válido" % QUESTS_PATH)
		return
	_quests = parsed
	JsonDir.merge_into(_quests, QUESTS_DIR)
	for id: String in _quests:
		_prepare(id)

func _prepare(id: String) -> void:
	var q: Dictionary = _quests[id]
	if not q.has("steps"):
		q["steps"] = [q.get("objective", {})]
	q["objective"] = q["steps"][0]
	# Quem entrega uma montaria tem uma fala sobre ela (data/mounts.json).
	var animal := Mounts.quest_mount(id)
	if not animal.is_empty():
		q["done"] = q.get("done", [Lang.t("Obrigado pela ajuda.")]) + [Mounts.info(animal).gift]
	var giver := String(q.get("giver_npc_id", ""))
	if not id in _by_giver.get_or_add(giver, []):
		_by_giver[giver].append(id)

## Missão montada em jogo (contratos do dia). Não aparece em `all_ids`.
func register(id: String, quest: Dictionary) -> void:
	_quests[id] = quest
	quest["dynamic"] = true
	_prepare(id)

func unregister(id: String) -> void:
	if _quests.get(id, {}).get("dynamic", false):
		_by_giver[String(_quests[id].get("giver_npc_id", ""))].erase(id)
		_quests.erase(id)

func given_by(npc_id: String) -> Array:
	return _by_giver.get(npc_id, [])

func steps(quest_id: String) -> Array:
	return get_quest(quest_id).get("steps", [])

## Conversa montada por QuestTalk (as antigas têm páginas próprias).
func is_scripted(quest_id: String) -> bool:
	return _quests.get(quest_id, {}).has("offer")

func get_quest(quest_id: String) -> Dictionary:
	if not _quests.has(quest_id):
		push_warning("QuestDB: quest_id desconhecido: %s" % quest_id)
		return {}
	return _quests[quest_id]

func has_quest(quest_id: String) -> bool:
	return _quests.has(quest_id)

func all_ids() -> Array:
	return _quests.keys().filter(func(id: String) -> bool: return not _quests[id].has("dynamic"))

## A oferta e o diário usam a mesma taxa de XP que a entrega.
## A decisão tomada pode somar um extra à recompensa (`by_choice`).
func reward(quest_id: String, option := "") -> Dictionary:
	var base: Dictionary = get_quest(quest_id).get("reward", {}).duplicate()
	var extra: Dictionary = base.get("by_choice", {}).get(option, {})
	base.erase("by_choice")
	for key in ["gold", "xp"]:
		if extra.has(key):
			base[key] = int(base.get(key, 0)) + int(extra[key])
	if extra.has("items"):
		base["items"] = base.get("items", []) + extra.items
	var animal := Mounts.quest_mount(quest_id)
	if not animal.is_empty():
		base["mount"] = animal
	return base

func reward_text(quest_id: String, option := "") -> String:
	var reward := reward(quest_id, option)
	var parts: Array[String] = []
	if reward.get("special_bag", false):
		parts.append(Lang.t("+%d espaços permanentes") % Inventory.SPECIAL_SLOTS)
	if int(reward.get("gold", 0)) > 0:
		parts.append(Lang.t("%d de ouro") % int(reward["gold"]))
	if int(reward.get("xp", 0)) > 0:
		var amount := int(reward["xp"]) * GameOptions.xp_multiplier
		var xp := str(int(amount)) if amount == floor(amount) else String.num(amount, 2).replace(".", ",")
		parts.append(xp + " XP")
	for it in reward.get("items", []):
		var iid := String((it as Dictionary).get("item_id", ""))
		parts.append("%s x%d" % [ItemDB.get_item(iid).get("name", iid), int((it as Dictionary).get("count", 1))])
	if reward.has("mount"):
		parts.append(Lang.t("montaria %s") % Mounts.mount_name(reward.mount))
	if option.is_empty() and get_quest(quest_id).get("reward", {}).has("by_choice"):
		parts.append(Lang.t("um extra conforme a sua decisão"))
	var faction := Reputation.faction_for_quest(quest_id)
	if quest_id in Reputation.HERO_QUESTS:
		parts.append(Lang.t("título Herói de Altarrubra (posto máximo na corte)"))
	if not faction.is_empty() and Reputation.rank(faction) < Reputation.quest_ids(faction).size():
		parts.append(Lang.t("+1 de reputação em ") + Reputation.title(faction))
	return ", ".join(parts)
