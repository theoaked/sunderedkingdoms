extends "res://tools/check_quest_content.gd"
## Só data/quests/final_altarrubra.json. Cada missão roda uma vez por opção e,
## na sala do Segundo Prato, uma vez com e outra sem a missa já celebrada.

func _play(id: String) -> void:
	var story := root.get_node("Story")
	var steps: Array = db.get_quest(id).steps
	var options: Array = steps.filter(func(s: Dictionary) -> bool: return s.type == "choice")[0].options
	for i in options.size():
		if id == "final_court_altarrubra":
			if i == 0:
				_mark_done("court_altarrubra_6")
			else:
				log_._state.erase("court_altarrubra_6")
		# Marcadas à mão, sem sinal: o elenco precisa saber que Dahlia voltou.
		_open_condition(db.get_quest(id).get("when", ""), id)
		for r: String in _reqs(id):
			_mark_done(r)
		story.touch(true)
		await _wait_frames()
		var picked: String = options[0].id
		await super(id)
		_expect(log_.choice_of(id) == picked, "%s: decisão %s" % [id, picked])
		await _wait_frames()
		var memory: Array = story.lore().keys().filter(func(l: String) -> bool:
			return l.begins_with("lembranca_") and "choice:%s:%s" % [id, picked] in Array(story.entry(l).get("when", [])))
		_expect(memory.size() == 1 and story.is_read(memory[0]), "%s: lembrança de %s" % [id, picked])
		# O teste escolhe a primeira opção: a próxima rodada começa pela outra.
		options.append(options.pop_front())
