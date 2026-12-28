extends "res://tools/check_quest_content.gd"
## Só data/quests/lore_mundo.json, uma vez por decisão. Antes, o aviso de Iris
## (star_6) com e sem rainha, as perguntas depois da entrega e os costumes dos
## moradores.
## Godot --headless --path . --script res://tools/check_quest_content_lore_mundo.gd -- --save-path=<pasta temporária>/ [--only=<parte do id>]

var _world_seen := false

func _play(id: String) -> void:
	if id == "contratos":
		return
	if not _world_seen:
		_world_seen = true
		await _world_talk()
	var options: Array = []
	for s: Dictionary in db.get_quest(id).steps:
		if s.has("options"):
			options = s.options
	if options.is_empty():
		await super(id)
		return
	for i in options.size():
		# A escolha joga sempre a primeira opção.
		var chosen := String(options[0].id)
		DECISIONS[id] = chosen
		print("%s: %s" % [id, chosen])
		await super(id)
		_expect(log_.choice_of(id) == chosen, "%s: decisão %s" % [id, chosen])
		options.append(options.pop_front())

func _text() -> String:
	return panel.lines_label.text

func _world_talk() -> void:
	var story := root.get_node("Story")
	for id: String in ["star_1", "star_2", "star_3", "star_4", "star_5"]:
		_mark_done(id)
	log_._state.erase("star_6")
	await _talk("cratera_iris")
	_expect(not _labels().any(func(l: String) -> bool: return l.contains("Cinco coroas")), "star_6 espera a rainha")
	_expect(await _press("O que falta para o aviso?") and _text().contains("conde"), "Iris explica o que falta")
	story.legacy_crown = true
	story.touch(true)
	await _wait_frames()
	await _talk("cratera_iris")
	_expect(_labels().any(func(l: String) -> bool: return l.contains("Cinco coroas")), "com rainha, star_6 aberta (%s)" % str(_labels()))
	_expect(not _labels().any(func(l: String) -> bool: return l.contains("O que falta")), "com rainha, sem a explicação")
	story.legacy_crown = false
	# Partida antiga: a etapa de Dahlia já começou, então há rainha.
	log_._state["star_6"] = {"status": 1, "progress": 0, "step": 1}
	story.deserialize(null)
	_expect(story.has_queen(), "star_6 em andamento num save antigo supõe a rainha")
	story.reset()
	log_._state.erase("star_6")
	# Quem já recebeu o pedido continua com assunto.
	_mark_done("raven_debt")
	_mark_done("cruz_unsent_name")
	await _talk("cruz_viuva")
	_expect(await _press("Você ficou com o botão?") and _text().contains("Alaric"), "pergunta depois da entrega")
	await _close()
	var spoken := {}
	for n in get_nodes_in_group("npc"):
		if n.has_meta("resident"):
			spoken[n.dialogue_id] = true
	_expect(spoken.has("folk_baker_ponte") and spoken.has("folk_watch_fortefrio") and spoken.has("folk_baker"), "moradores com costume próprio onde há")

	for id: String in ["star_1", "star_2", "star_3", "star_4", "star_5"]:
		log_._state.erase(id)
