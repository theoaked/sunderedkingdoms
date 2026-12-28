extends "res://tools/check_quest_content.gd"
## Joga data/quests/final_porto.json: os dois finais do Porto e o registro das
## rotas, uma vez por decisão e por rota. Confere também que cada objetivo é
## alcançável a pé da escada, que a sala do chefe fica fechada até a hora, e o
## que muda na cidade depois.

const RUNS := {
	"final_court_porto_bruma": [
		{"pick": "publicar", "old": "liberar", "note": "porto_lem_apito_publicar", "piece": "porto_depoimento", "gone": "porto_leitura", "npc": "porto_nilda", "at": [731, 120]},
		{"pick": "familias", "old": "taxar", "note": "porto_lem_apito_familias", "piece": "porto_leitura", "gone": "porto_depoimento", "npc": "porto_nilda", "at": [651, 104]},
		{"pick": "familias", "old": "", "note": "porto_lem_apito_familias", "piece": "porto_luz_janela", "gone": "porto_depoimento", "npc": "porto_jacinta", "at": [656, 106]}],
	"final_guilda_porto_bruma": [
		{"pick": "conves", "old": "liberar", "note": "porto_lem_estrela_conves", "piece": "porto_estrela_linha", "gone": "porto_cofre_rotas", "npc": "porto_enfermeira", "at": [733, 109]},
		{"pick": "remos", "old": "taxar", "note": "porto_lem_estrela_remos", "piece": "porto_estrela_linha", "gone": "porto_cofre_rotas", "npc": "porto_fiscal", "at": [733, 109]}],
	"porto_registro": [
		{"pick": "irmandade", "old": "", "note": "porto_lem_registro_irmandade", "piece": "porto_cofre_rotas", "gone": "porto_tres_envelopes", "npc": "porto_marejada", "at": [731, 112]},
		{"pick": "familias", "old": "", "note": "porto_lem_registro_familias", "piece": "porto_tres_envelopes", "gone": "porto_cofre_rotas", "npc": "porto_marejada", "at": [731, 112]}],
}
var _types := {}

## Quem muda de papel existe na cena, com a conversa que o elenco manda.
func _check_data(ids: Array) -> void:
	super(ids)
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cast/porto.json"))
	for id: String in cast:
		var c: Dictionary = cast[id]
		if c.has("over"):
			var npc := _npc(c.over)
			_expect(npc != null, "%s: %s não está na cena" % [id, c.over])
			if npc != null and not c.has("when"):
				_expect(npc.dialogue_id == c.dialogue, "%s: conversa %s" % [id, npc.dialogue_id])

## Com os finais entregues, toda conversa com variante abre e tem o que dizer.
func _talk_around(what: String) -> void:
	var changed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue_variants/porto.json"))
	var opened := 0
	for npc: Node in get_nodes_in_group("npc"):
		if not changed.has(String(npc.dialogue_id)):
			continue
		await _close()
		bus.dialogue_requested.emit(npc)
		await process_frame
		opened += 1
		_expect(panel.visible and not panel.lines_label.text.is_empty(), "%s: conversa vazia com %s" % [what, npc.npc_id])
	await _close()
	_expect(opened >= 40, "%s: só %d conversas mudadas na cena" % [what, opened])
	print("%s: %d conversas mudadas" % [what, opened])

func _play(id: String) -> void:
	var story := root.get_node("Story")
	for run: Dictionary in RUNS.get(id, [{}]):
		if world.current_map_id != "overworld":
			await _close()
			world.load_map_now("overworld")
			await _wait_frames(4)
		DECISIONS[id] = run.pick
		log_._state["court_porto_bruma_4"] = {"status": 3, "progress": 0, "step": 0, "choice": run.old}
		log_._state.erase(id)
		for e: String in story.lore():
			if e.begins_with("porto_"):
				story.read.erase(e)
		story.touch(true)
		await _wait_frames(4)
		_types = {}
		await super(id)
		var what := "%s (%s)" % [id, run.pick]
		_expect(log_.choice_of(id) == run.pick, what + ": decisão guardada")
		_expect(story.is_read(run.note), what + ": lembrança " + run.note)
		if world.current_map_id != "overworld":
			world.load_map_now("overworld")
		await _wait_frames(8)
		var sw: Node = current_scene.get_node("World/StoryWorld")
		_expect(sw.pieces.has(run.piece), what + ": cena com " + run.piece)
		_expect(not sw.pieces.has(run.gone), what + ": cena sem " + run.gone)
		var npc := _npc(run.npc)
		_expect(npc != null and grid.world_to_cell(npc.global_position) == Vector2i(run.at[0], run.at[1]), what + ": elenco com " + run.npc)
		print("%s: etapas %s" % [what, " ".join(_types.keys())])
		if id == "porto_registro":
			await _talk_around(what)

func _step(id: String, step: Dictionary, at: String) -> void:
	_types["%d-%s" % [log_.step_index(id) + 1, step.type]] = true
	if step.has("map"):
		await _on_foot(id, step, at)
	if step.type != "choice":
		await super(id, step, at)
		return
	await _talk(step.target, String(step.get("map", "overworld")))
	_expect(await _press(String(step.ask)), at + ": assunto (%s)" % str(_labels()))
	var label: String = step.options.filter(func(o: Dictionary) -> bool: return o.id == DECISIONS[id])[0].label
	_expect(await _press(label), at + ": resposta (%s)" % str(_labels()))

## Da escada até cada ponto da etapa, só andando, com as portas como estão.
func _on_foot(id: String, step: Dictionary, at: String) -> void:
	await _close()
	if world.current_map_id != step.map:
		world.load_map_now(step.map)
	await _wait_frames(6)
	var maps: Script = load("res://scripts/world/finale_map.gd")
	var seen := {maps.mark(step.map, "S"): true}
	var queue: Array = seen.keys()
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not seen.has(c + d) and grid.is_walkable(c + d):
				seen[c + d] = true
				queue.append(c + d)
	var goals: Array = step.get("points", []) + step.get("options", []).filter(func(o: Dictionary) -> bool: return o.has("cell"))
	if step.has("cell"):
		goals.append(step)
	for g: Dictionary in goals:
		_expect(seen.has(Vector2i(int(g.cell[0]), int(g.cell[1]))), "%s: %s fora de alcance a pé" % [at, g.cell])
	if step.has("to"):
		_expect(seen.has(Vector2i(int(step.to[0]), int(step.to[1]))), at + ": destino fora de alcance a pé")
	if step.has("target"):
		var npc := _npc(step.target)
		_expect(npc != null and [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(d: Vector2i) -> bool: return seen.has(grid.world_to_cell(npc.global_position) + d)), at + ": pessoa fora de alcance")
	var boss: Dictionary = db.steps(id).filter(func(s: Dictionary) -> bool: return s.type == "boss")[0]
	var open: bool = seen.has(Vector2i(int(boss.cell[0]), int(boss.cell[1])))
	_expect(open == (log_.step_index(id) >= db.steps(id).find(boss)), at + ": sala do chefe %s" % ("aberta cedo" if open else "fechada"))
	for e: String in root.get_node("Story").lore():
		var info: Dictionary = root.get_node("Story").entry(e)
		if step.type == "boss" and info.get("map") == step.map and not info.has("when"):
			_expect(seen.has(Vector2i(int(info.cell[0]), int(info.cell[1]))), "%s: crônica %s fora de alcance" % [at, e])
