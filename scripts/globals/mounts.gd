extends Node
## Montarias do jogador: quais ele tem e qual está equipada. O catálogo fica
## em data/mounts.json e a arte em assets/mounts (tools/build_mounts.py).
##
## Um haras vende as montarias do bioma dele, mas mostra todas as compradas:
## a equipada vale no mapa inteiro. Quem monta e desmonta é o nó Riding, filho
## do jogador (scripts/mounts/riding.gd).

signal changed

const PATH := "res://data/mounts.json"
const ART := "res://assets/mounts/"

var owned: Array[String] = []
var active := ""

var _data: Dictionary = {}
var _art: Dictionary = {}
var _by_quest: Dictionary = {}
var _biomes: Dictionary = {}

func _ready() -> void:
	_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_art = JSON.parse_string(FileAccess.get_file_as_string(ART + "mounts.json"))
	for id: String in catalog():
		var quest := String(info(id).get("quest", ""))
		if not quest.is_empty():
			_by_quest[quest] = id
	EventBus.quest_completed.connect(_on_quest_completed)

# ---------------------------------------------------------------- catálogo

func catalog() -> Dictionary:
	return _data.mounts

func info(id: String) -> Dictionary:
	return catalog().get(id, {})

func species(id: String) -> Dictionary:
	return _data.species.get(info(id).get("species", ""), {})

func mount_name(id: String) -> String:
	return String(info(id).get("name", id))

## Bônus sobre a velocidade a pé (0.6 = 60% mais rápido).
func speed(id: String) -> float:
	return float(info(id).get("speed", 0.0))

func speed_text(id: String) -> String:
	return "+%d%% de velocidade" % roundi(speed(id) * 100.0)

## {cell, columns, ground, behind, flank, seats}
func art(id: String) -> Dictionary:
	return _art.species[_art.looks[id]].merged({"cell": _art.cell, "columns": _art.columns, "ground": _art.ground})

func texture(id: String) -> Texture2D:
	return load(ART + id + ".png")

func icon(id: String) -> Texture2D:
	return load(ART + "icons/" + id + ".png")

## À venda neste bioma, da mais barata para a mais cara.
func stock(biome: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in catalog():
		if biome in info(id).get("biomes", []):
			out.append(id)
	out.sort_custom(func(a: String, b: String) -> bool: return price(a) < price(b))
	return out

## Bioma do assentamento onde fica o haras.
func stable_biome(stable_id: String) -> String:
	if _biomes.is_empty():
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
		for s: Dictionary in layout.settlements:
			_biomes[s.id] = s.biome
	return _biomes.get(stable_id, "")

func price(id: String) -> int:
	return int(info(id).get("price", 0))

# ------------------------------------------------------------------ posse

func owns(id: String) -> bool:
	return id in owned

func buy(id: String, inv: Inventory) -> bool:
	if owns(id) or price(id) <= 0 or inv == null or not inv.spend_gold(price(id)):
		return false
	grant(id)
	return true

## Dá a montaria. A primeira já fica equipada.
func grant(id: String) -> bool:
	if owns(id) or info(id).is_empty():
		return false
	owned.append(id)
	if active.is_empty():
		active = id
	changed.emit()
	return true

func equip(id: String) -> bool:
	if not owns(id) or active == id:
		return false
	active = id
	changed.emit()
	return true

# --------------------------------------------------------------- missões

## Montaria que a missão entrega ("" = nenhuma).
func quest_mount(quest_id: String) -> String:
	return _by_quest.get(quest_id, "")

func _on_quest_completed(quest_id: String) -> void:
	var id := quest_mount(quest_id)
	if not id.is_empty() and grant(id):
		EventBus.toast_requested.emit("Nova montaria: %s (%s)" % [mount_name(id), InputHints.hint("mount")])

## Partida antiga: entrega as montarias das missões que já tinham acabado.
func sync_rewards() -> Array[String]:
	var found: Array[String] = []
	for quest: String in _by_quest:
		if QuestLog.get_status_string(quest) == "completed" and grant(_by_quest[quest]):
			found.append(_by_quest[quest])
	return found

# ------------------------------------------------------------------- save

func reset() -> void:
	owned.clear()
	active = ""
	changed.emit()

func serialize() -> Dictionary:
	return {"owned": owned.duplicate(), "active": active}

func deserialize(data: Dictionary) -> void:
	owned.clear()
	for id in data.get("owned", []):
		if not info(String(id)).is_empty() and not owns(String(id)):
			owned.append(String(id))
	active = String(data.get("active", ""))
	if not owns(active):
		active = "" if owned.is_empty() else owned[0]
	changed.emit()
