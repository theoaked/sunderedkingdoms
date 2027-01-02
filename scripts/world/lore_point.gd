class_name LorePoint
extends QuestPoint
## Pedaço de lore no mundo: livro, placa, papel ou objeto que se examina. Fica
## no lugar depois de lido; só o losango some.

const FRESH := Color(0.55, 0.85, 1.0)
var lore_id := ""

func _relic() -> String:
	match lore_id:
		"bastiao_carroca":
			return "cart_toy"
		"porto_casa_verde", "segundo_prato_padeirinha":
			return "height_marks"
		"roda_zulmira":
			return "old_wheel"
	return super._relic()

func setup_lore(id: String) -> void:
	lore_id = id
	var e := Story.entry(id)
	setup("", -1, {"kind": e.get("kind", "tablet"), "verb": e.get("verb", Lang.t("Ler")), "label": e.title})

func _write_label() -> void:
	_label.text = "%s\n%s (%s)" % [info.label, info.verb, InputHints.hint("interact")]

func refresh() -> void:
	_fresh = not Story.is_read(lore_id)
	_done = false
	_write_label()
	_update_light()
	queue_redraw()

func interact(_player: Node = null) -> void:
	EventBus.note_requested.emit(String(info.label), Story.entry(lore_id).lines)
	Story.mark_read(lore_id)
	refresh()

func _marker_color() -> Color:
	return FRESH
