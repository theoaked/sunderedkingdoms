extends "res://tools/check_quest_content.gd"
## Joga os dois finais de Fortefrio, cada um com as duas decisões, e confere o
## que muda: rotas por decisão antiga, elenco, crônicas, falas e lembranças.
## Uso: ver check_quest_content.gd (aceita --only=court ou --only=guilda).

const COURT := "final_court_fortefrio"
const GUILD := "final_guilda_fortefrio"
## Uma volta por decisão. `home` é a decisão antiga sobre Valgelo ("" = nunca
## decidiu); `other` diz se o outro final já foi feito.
const RUNS := {
	COURT: [
		{"pick": "parteira", "home": "voltar", "other": false, "memory": "fortefrio_lembranca_certidao_a",
			"people": {"parteira_valgelo": Vector2i(161, -271), "filha_valgelo": Vector2i(153, -271)}},
		{"pick": "filha", "home": "memorial", "other": true, "memory": "fortefrio_lembranca_certidao_b",
			"people": {"parteira_valgelo": Vector2i(335, -186), "filha_valgelo": Vector2i(471, -255)}}],
	GUILD: [
		{"pick": "preservar", "home": "", "other": false, "memory": "fortefrio_lembranca_dado_a",
			"people": {"leif_sentinela": Vector2i(215, -267)}, "piece": "fortefrio_ausentes", "gone": "fortefrio_terceira_caneca"},
		{"pick": "desfazer", "home": "voltar", "other": true, "memory": "fortefrio_lembranca_dado_b",
			"people": {"leif_sentinela": Vector2i(215, -267)}, "piece": "fortefrio_terceira_caneca", "gone": "fortefrio_ausentes"}]}
const SEATS := {COURT: "court_fortefrio", GUILD: "market_guilda_fortefrio"}
const MAPS := {COURT: "fin_hora_valgelo", GUILD: "fin_garganta_eco"}

func _play(id: String) -> void:
	if not RUNS.has(id):
		await super(id)
		return
	var story := root.get_node("Story")
	var dialogues := root.get_node("DialogueDB")
	var maps: Script = load("res://scripts/world/finale_map.gd")
	var other := GUILD if id == COURT else COURT
	var pages: Array = []
	for run: Dictionary in RUNS[id]:
		var at := "%s [%s]" % [id, run.pick]
		await _close()
		if world.current_map_id != "overworld":
			world.load_map_now("overworld")
			await _wait_frames(4)
		for q: String in [id, other]:
			log_._state.erase(q)
		for f in ["court_fortefrio", "market_guilda_fortefrio"]:
			for n in range(1, 7):
				_mark_done("%s_%d" % [f, n])
		if not run.home.is_empty():
			log_._state["court_fortefrio_4"]["choice"] = run.home
		if run.other:
			_mark_done(other)
			log_._state[other]["choice"] = "parteira" if other == COURT else "preservar"
		for m: String in [run.memory, run.get("piece", "")]:
			story.read.erase(m)
		log_.step_changed.emit(id)
		await _wait_frames(4)
		await _close()
		var gate: Variant = maps.def(MAPS[id]).entrance.gate
		_expect(not story.check(gate), at + ": entrada fechada para quem chega cedo")
		_expect(_npc("leif_sentinela") != null, at + ": Leif na cidade")
		DECISIONS[id] = run.pick
		await super(id)
		_expect(log_.choice_of(id) == run.pick, at + ": decisão guardada (%s)" % log_.choice_of(id))
		_expect(story.check(gate), at + ": entrada aberta depois")
		await _wait_frames(6)
		await _close()
		if world.current_map_id != "overworld":
			world.load_map_now("overworld")
			await _wait_frames(6)
		_expect(story.is_read(run.memory), at + ": lembrança")
		for npc: String in run.people:
			var who := _npc(npc)
			_expect(who != null and grid.world_to_cell(who.global_position) == run.people[npc], at + ": %s no lugar" % npc)
		var sw: Node = current_scene.get_node("World/StoryWorld")
		if run.has("piece"):
			_expect(sw.pieces.has(run.piece) and not sw.pieces.has(run.gone), at + ": peça da sede")
		_expect(_npc(SEATS[id]) != null and _npc(SEATS[id]).visible, at + ": quem chama está na sede")
		# A conversa da sede traz a fala da decisão mesmo com os seis serviços prontos.
		await _talk(SEATS[id])
		var more: Array = dialogues.get_dialogue(SEATS[id]).get("more", [])
		_expect(not more.is_empty() and panel.lines_label.text.contains(String(more[0])), at + ": fala da sede")
		pages.append(more)
		await _close()
	_expect(pages[0] != pages[1], id + ": as decisões mudam a fala da sede")
