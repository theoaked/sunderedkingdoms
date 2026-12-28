extends "res://tools/check_quest_content.gd"
## Joga os dois finais de Solmorto por todas as entradas (decisões antigas) e
## pelas duas decisões de cada um, e confere o que fica no mundo depois.
## Godot --headless --path . --script res://tools/check_quest_content_final_solmorto.gd -- --save-path=<pasta temporária>/ [--only=court|guilda]

## Missão -> [decisão, decisões antigas ("" = nunca decidiu), quem fica na sede,
## quem não fica, lembrança]
const ROUTES := {
	"final_court_solmorto": [
		["nomes", {"court_solmorto_4": "igual", "court_solmorto_6": "escrever"}, "solmorto_halima", "solmorto_bashir", "lembranca_tabua_nomes"],
		["direito", {"court_solmorto_4": "sede", "court_solmorto_6": "guardar"}, "solmorto_bashir", "solmorto_halima", "lembranca_tabua_direito"],
		["nomes", {"court_solmorto_4": "", "court_solmorto_6": ""}, "solmorto_halima", "solmorto_bashir", "lembranca_tabua_nomes"]],
	"final_guilda_solmorto": [
		["limite", {"market_guilda_solmorto_6": "agua"}, "solmorto_copeiro", "solmorto_fiscal", "lembranca_copo_limite"],
		["nadir", {"market_guilda_solmorto_6": "muro"}, "solmorto_fiscal", "solmorto_copeiro", "lembranca_copo_nadir"],
		["limite", {"market_guilda_solmorto_6": ""}, "solmorto_copeiro", "solmorto_fiscal", "lembranca_copo_limite"]],
}

func _play(id: String) -> void:
	if not ROUTES.has(id):
		await super(id)
		return
	var story := root.get_node("Story")
	for route: Array in ROUTES[id]:
		var at := "%s %s" % [id, route]
		_reset(id, route[1], story)
		await _too_early(id, at)
		DECISIONS[id] = route[0]
		await super(id)
		await _wait_frames(4)
		if world.current_map_id != "overworld":
			world.load_map_now("overworld")
			await _wait_frames(8)
		_expect(log_.choice_of(id) == route[0], at + ": decisão")
		_expect(_npc(route[2]) != null, "%s: %s na sede" % [at, route[2]])
		_expect(_npc(route[3]) == null, "%s: sem %s na sede" % [at, route[3]])
		_expect(story.is_read(route[4]), at + ": lembrança")
		_names(at, route[1].get("court_solmorto_6", ""))
		await _paths(id, at)

## Uma partida nova até a véspera do final.
func _reset(id: String, before: Dictionary, story: Node) -> void:
	log_._state.erase(id)
	for r: String in log_._state.keys():
		log_._state[r].erase("choice")
	for city: String in ["court_solmorto", "market_guilda_solmorto"]:
		for n in 6:
			_mark_done("%s_%d" % [city, n + 1])
	for q: String in before:
		if not String(before[q]).is_empty():
			log_._state[q]["choice"] = before[q]
	story.read.clear()
	story._notes.clear()
	story.touch(true)

## Antes de girar a chave, a escada não abre.
func _too_early(id: String, at: String) -> void:
	await _wait_frames(3)
	var map: String = {"final_court_solmorto": "fin_chancelaria", "final_guilda_solmorto": "fin_odres"}[id]
	var gate: Variant = load("res://scripts/world/finale_map.gd").def(map).entrance.gate
	_expect(not root.get_node("Story").check(gate), at + ": entrada fechada antes da hora")

## Se Amin guardou o nome, ninguém o diz em voz alta.
func _names(at: String, chosen: String) -> void:
	if chosen == "escrever":
		return
	var dialogues := root.get_node("DialogueDB")
	for page: String in dialogues._dialogues:
		_expect(not JSON.stringify(dialogues.get_dialogue(page)).contains("Azil"), "%s: %s diz o nome do rei" % [at, page])
	var lore: Dictionary = root.get_node("Story").lore()
	for note: String in lore:
		if note.contains("solmorto") or note.begins_with("chancelaria"):
			_expect(not JSON.stringify(lore[note].lines).contains("Azil"), "%s: %s diz o nome do rei" % [at, note])

## Com a história contada, do começo do mapa se chega a tudo.
func _paths(id: String, at: String) -> void:
	var map := "fin_chancelaria" if id == "final_court_solmorto" else "fin_odres"
	var finales: Script = load("res://scripts/world/finale_map.gd")
	world.load_map_now(map)
	await _wait_frames(8)
	var start: Vector2i = finales.mark(map, "S")
	var goals := {"saída do fim": finales.mark(map, "Z")}
	var lore: Dictionary = root.get_node("Story").lore()
	for note: String in lore:
		if lore[note].get("map") == map and root.get_node("Story").check(lore[note].get("when", "")):
			goals[note] = finales.place(map, lore[note].cell)
	for what: String in goals:
		_expect(grid.is_walkable(goals[what]) and not grid.find_path(start, goals[what], player, true).is_empty(), "%s: caminho até %s" % [at, what])
	world.load_map_now("overworld")
	await _wait_frames(8)
