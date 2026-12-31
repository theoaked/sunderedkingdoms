extends Node
## Autoload `Story`: o que a lore muda no mundo. Guarda as crônicas lidas,
## responde às condições usadas por conversas, missões, elenco e portas, e
## sabe quem governa Altarrubra. Ver docs/desenvolvimento/conteudo/historia.md.
##
## Condição (`check`): "" vale sempre; lista = todas; {"any": [...]} = uma
## delas; "!x" nega. Textos aceitos:
##   done:<missão>                 entregue
##   active:<missão>               aceita e ainda não entregue
##   past:<missão>:<n>             já passou da etapa n (1 = a primeira)
##   at:<missão>:<n>               está na etapa n
##   choice:<missão>:<opção>       decisão tomada
##   crown:regencia | crown:rainha quem governa Altarrubra
##   lore:<id>                     crônica lida ou lembrança obtida
##   rank:<facção>:<n>             posto n ou maior
##   quest_status, quest_available, quest_locked, has_item, perks_spent
##                                 (as antigas de data/dialogues.json)

const LORE_DIR := "res://data/lore"
## Entregar esta missão devolve o trono a Dahlia e dá o posto máximo da corte.
const CROWN_QUEST := "trono_8"
static var CATEGORIES := Lang.dict({
	"historia": "História", "deuses": "Os oito deuses", "costumes": "Costumes",
	"estrada": "Papéis da estrada", "tribos": "Tribos", "pista": "Pistas", "lembranca": "Lembranças",
})

## Algo mudou (missão, leitura, save): o mundo refaz elenco, portas e peças.
signal changed

## id da crônica -> true
var read: Dictionary = {}
## Save anterior ao trono vazio, com serviços já prestados à rainha.
var legacy_crown := false

var _lore: Dictionary = {}
var _notes: Array = []
var _queued := false
var _silent := false

func _ready() -> void:
	JsonDir.merge_into(_lore, LORE_DIR)
	QuestLog.step_changed.connect(func(_id: String) -> void: touch())
	QuestLog.restored.connect(func() -> void: touch(true))
	EventBus.dialogue_closed.connect(_show_next_note)

# ------------------------------------------------------------------ crônicas

func lore() -> Dictionary:
	return _lore

func entry(id: String) -> Dictionary:
	return _lore.get(id, {})

func is_read(id: String) -> bool:
	return read.has(id)

func mark_read(id: String) -> void:
	if read.has(id) or not _lore.has(id):
		return
	read[id] = true
	if not _silent:
		EventBus.toast_requested.emit(Lang.t("Crônicas: %s") % _lore[id].title)
	touch()

## Refaz tudo uma vez por quadro, por mais sinais que cheguem.
func touch(silent := false) -> void:
	_silent = _silent or silent
	if not _queued:
		_queued = true
		_refresh.call_deferred()

func _refresh() -> void:
	_queued = false
	# Pistas e lembranças não têm lugar no mundo: chegam pela condição.
	for id: String in _lore:
		var e: Dictionary = _lore[id]
		if read.has(id) or e.has("cell") or not check(e.get("when", "")):
			continue
		read[id] = true
		if not _silent:
			if e.get("show", true):
				_notes.append(id)
			else:
				EventBus.toast_requested.emit(Lang.t("Crônicas: %s") % e.title)
	_silent = false
	changed.emit()
	# Entregue a missão, a conversa pode já ter fechado.
	_show_next_note.call_deferred()

## A pista aparece quando a conversa que a trouxe termina.
func _show_next_note() -> void:
	if _notes.is_empty() or get_tree().paused:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var id: String = _notes.pop_front()
	EventBus.note_requested.emit(String(_lore[id].title), _lore[id].lines)

func pending_notes() -> int:
	return _notes.size()

# ------------------------------------------------------------------ Altarrubra

func has_queen() -> bool:
	return legacy_crown or QuestLog.get_status(CROWN_QUEST) >= QuestLog.Status.COMPLETABLE

# ------------------------------------------------------------------ condições

func check(cond: Variant) -> bool:
	if cond is Array:
		return cond.all(check)
	if cond is Dictionary:
		return cond.get("any", []).any(check)
	var text := String(cond)
	if text.is_empty():
		return true
	if text.begins_with("!"):
		return not check(text.substr(1))
	var p := text.split(":")
	match p[0]:
		"done": return QuestLog.get_status(p[1]) == QuestLog.Status.COMPLETED
		"active": return QuestLog.get_status(p[1]) in [QuestLog.Status.ACTIVE, QuestLog.Status.COMPLETABLE]
		"past": return QuestLog.get_status(p[1]) >= QuestLog.Status.COMPLETABLE or QuestLog.get_status(p[1]) == QuestLog.Status.ACTIVE and QuestLog.step_index(p[1]) >= int(p[2])
		"at": return QuestLog.get_status(p[1]) == QuestLog.Status.ACTIVE and QuestLog.step_index(p[1]) == int(p[2]) - 1
		"choice": return QuestLog.choice_of(p[1]) == p[2]
		"crown": return has_queen() == (p[1] == "rainha")
		"lore": return read.has(p[1])
		"rank": return Reputation.rank(p[1]) >= int(p[2])
		"quest_status": return QuestLog.get_status_string(p[1]) == p[2]
		"quest_available": return QuestLog.is_available(p[1])
		"quest_locked": return QuestLog.get_status(p[1]) == QuestLog.Status.NOT_STARTED and not QuestLog.requirements_met(p[1])
		"has_item":
			var player := get_tree().get_first_node_in_group("player")
			var inv := player.get_node_or_null("Inventory") as Inventory if player else null
			return inv != null and inv.has_item(p[1], int(p[2]) if p.size() > 2 else 1)
		"perks_spent": return PerkSystem.spent_points() > 0
	push_warning("Story: condição desconhecida: %s" % text)
	return true

## Toda missão citada na condição existe? (validação dos dados)
static func quests_in(cond: Variant) -> Array:
	if cond is Array or cond is Dictionary:
		var out: Array = []
		for c: Variant in (cond if cond is Array else cond.get("any", [])):
			out.append_array(quests_in(c))
		return out
	var p := String(cond).trim_prefix("!").split(":")
	return [p[1]] if p[0] in ["done", "active", "past", "at", "choice", "quest_status", "quest_available", "quest_locked"] else []

# ------------------------------------------------------------------ save

func serialize() -> Dictionary:
	return {"read": read.keys(), "legacy_crown": legacy_crown}

## `data` nulo = save anterior a esta história.
func deserialize(data: Variant) -> void:
	_notes.clear()
	read = {}
	if data is Dictionary:
		for id: String in data.get("read", []):
			if _lore.has(id):
				read[id] = true
		legacy_crown = bool(data.get("legacy_crown", false))
	else:
		legacy_crown = _served_queen()
	touch(true)

func reset() -> void:
	_notes.clear()
	read = {}
	legacy_crown = false
	touch(true)

func _served_queen() -> bool:
	if QuestLog.get_status("star_6") != QuestLog.Status.NOT_STARTED:
		return true
	return Reputation.quest_ids("court_altarrubra").any(func(id: String) -> bool: return QuestLog.get_status(id) != QuestLog.Status.NOT_STARTED)
