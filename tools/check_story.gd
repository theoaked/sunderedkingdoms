extends "res://tools/check_save_menu.gd"
## Fundação da história: condições, elenco, crônicas, variantes, mapas dos
## finais, etapas `boss` e `decide`, portas, lembrança da luta e save. E os
## dados de data/lore, data/cast, data/finales e data/dialogue_variants.
## Godot --headless --path . --script res://tools/check_story.gd -- --save-path=<pasta temporária>/

const TEST_MAP := {
	"name": "Sala de Prova", "loot_biome": "forest", "level": [10, 12], "tier": 1, "material": "crypt", "ambience": "crypt",
	"entrance": {"cell": [6, 0], "back": [5, 0], "gate": "done:prova_antes", "locked": "Ainda não."},
	"legend": {"#": "crypt_wall_0", ".": ["crypt_floor_0", "crypt_floor_1"]}, "objects": {"T": "torch"},
	"rows": [
		"####################",
		"#......#...........#",
		"#.S....#...........#",
		"#......#...........#",
		"#.X....D.....B.....#",
		"#......#...........#",
		"#..T...#...........#",
		"####################"],
	"boss_room": [8, 1, 11, 6],
	"gates": [{"cells": [[7, 4]], "kind": "door", "when": "past:prova:1"}],
}
const TEST_QUESTS := {
	"prova_antes": {"name": "Antes", "description": "x", "giver_npc_id": "bastiao_nilo", "offer": ["a"], "done": ["b"],
		"steps": [{"type": "visit", "cell": [0, 0]}], "reward": {"gold": 1}},
	"prova": {"name": "Prova", "description": "x", "giver_npc_id": "bastiao_nilo", "offer": ["a"], "done": ["b"], "when": "done:prova_antes",
		"steps": [
			{"type": "use", "map": "fin_prova", "kind": "lever", "points": [{"cell": [5, 2], "label": "Trava"}]},
			{"type": "boss", "map": "fin_prova", "cell": [13, 4], "mob": "skeleton", "name": "Guarda de Prova"},
			{"type": "decide", "map": "fin_prova", "cell": [15, 2], "label": "Mesa", "lines": ["E agora?"], "options": [
				{"id": "sim", "label": "Guardar.", "reply": ["Guardado."]}, {"id": "nao", "label": "Soltar."}]},
			{"type": "visit", "if": "choice:prova:nao", "cell": [0, 0]},
			{"type": "talk", "if": "sim", "target": "bastiao_nilo", "target_name": "Niles", "lines": ["Fim."]}],
		"reward": {"gold": 5}},
}
var ok := 0
var story: Node
var log_: Node
var db: Node
var grid: Node
var world: Node
var player: Node2D
var panel: Node

func _expect(cond: bool, text: String) -> void:
	if cond:
		ok += 1
	else:
		failures += 1
		print("FALHOU: ", text)

func _run() -> void:
	if not _prepare():
		return
	story = root.get_node("Story")
	log_ = root.get_node("QuestLog")
	db = root.get_node("QuestDB")
	grid = root.get_node("Grid")
	world = root.get_node("WorldManager")
	var finales: Script = load("res://scripts/world/finale_map.gd")
	var casting: Script = load("res://scripts/world/story_world.gd")
	_data(finales, casting)
	finales.register("fin_prova", TEST_MAP)
	root.get_node("WorldRegions").reload()
	for id: String in TEST_QUESTS:
		db._quests[id] = TEST_QUESTS[id].duplicate(true)  # como se viesse de arquivo
	casting.cast()["prova_dalia"] = {"over": "bastiao_nilo", "npc": "prova_nilo", "name": "Outro Niles", "look": "trigal_camponesa", "dialogue": "bastiao_nilo", "when": "at:prova:2"}
	casting.cast()["prova_extra"] = {"npc": "prova_extra", "name": "Extra", "look": "trigal_camponesa", "dialogue": "folk_baker", "cell": [0, 7], "when": "active:prova"}
	story.lore()["prova_placa"] = {"title": "Placa de prova", "lines": ["Linha."], "category": "historia", "cell": [0, 4]}
	story.lore()["prova_pista"] = {"title": "Pista de prova", "lines": ["Pista."], "category": "pista", "when": "done:prova_antes"}
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames()
	player = current_scene.get_node("Player")
	panel = current_scene.get_node("DialoguePanel")
	await _cast_and_lore()
	await _finale()
	await _save()
	await _pieces_in_world()
	print("check_story: %d ok, %d falha(s)" % [ok, failures])
	quit(1 if failures else 0)

func _npc(id: String) -> Node:
	for n in get_nodes_in_group("npc"):
		if String(n.npc_id) == id and not n.is_queued_for_deletion():
			return n
	return null

func _goto(cell: Vector2i) -> void:
	player._mover.teleport(grid.cell_to_world(grid.nearest_free(cell, player)))
	await create_timer(0.4).timeout

func _cast_and_lore() -> void:
	var sw: Node = current_scene.get_node("World/StoryWorld")
	_expect(sw.pieces.has("prova_placa") and _npc("prova_extra") == null, "crônica no mundo, extra fora")
	_expect(grid.is_walkable(Vector2i(0, 7)), "célula do extra livre")
	sw.pieces.prova_placa.interact(player)
	_expect(panel.visible and story.is_read("prova_placa"), "ler a placa")
	panel._close()
	_expect(sw.pieces.prova_placa.can_interact(), "placa pode ser relida")
	log_.start_quest("prova")
	_expect(log_.get_status("prova") == 0, "`when` segura a missão")
	log_._state["prova_antes"] = {"status": 3, "progress": 0, "step": 0}
	log_.step_changed.emit("prova_antes")
	await _wait_frames()
	_expect(story.is_read("prova_pista") and panel.visible, "pista aparece sozinha")
	panel._close()
	_expect(log_.start_quest("prova"), "missão aberta")
	await _wait_frames()
	_expect(_npc("prova_extra") != null and not grid.is_walkable(Vector2i(0, 7)), "extra entrou e ocupa a célula")
	var menu: Node = current_scene.find_child("QuestsTab", true, false)
	if menu:
		menu.show_chronicles(true)
		_expect(menu._list.get_child_count() == 4, "aba de crônicas (%d)" % menu._list.get_child_count())
		menu.show_chronicles(false)

func _finale() -> void:
	var target: Script = load("res://scenes/ui/quest_target.gd")
	_expect(target.find_target(self, "prova", player.global_position).get("kind") == "exit", "marcador aponta a entrada")
	world.load_map_now("fin_prova")
	await _wait_frames(8)
	_expect(world.current_map_id == "fin_prova" and grid.world_to_cell(player.global_position) == Vector2i(2, 2), "entrou no final")
	_expect(not grid.is_walkable(Vector2i(7, 4)), "porta fechada")
	await _goto(Vector2i(5, 2))
	var qw: Node = current_scene.get_node("World/QuestWorld")
	qw.state_of("prova").nodes[0].interact(player)
	await create_timer(0.5).timeout
	_expect(grid.is_walkable(Vector2i(7, 4)), "porta aberta")
	_expect(log_.step_index("prova") == 1, "etapa do chefe")
	_expect(not is_instance_valid(qw.state_of("prova").get("battle")), "luta espera o jogador")
	await _goto(Vector2i(10, 4))
	var fight: Node = qw.state_of("prova").get("battle")
	_expect(is_instance_valid(fight), "luta começou")
	fight.shield(true)
	var before: int = fight.boss.stats.hp
	fight.boss.stats.take_damage(50, player)
	_expect(fight.boss.stats.hp == before, "escudo segura o dano")
	fight.shield(false)
	fight.boss.stats.take_damage(5, player)
	_expect(fight.boss.stats.hp < before, "sem escudo, dói")
	var hp: int = player.get_node("Stats").hp
	fight.warn(load("res://scripts/finales/finale_fight.gd").disc(grid.cell_of(player), 1.5), 0.2)
	await create_timer(0.5).timeout
	_expect(player.get_node("Stats").hp < hp, "golpe avisado acerta")
	fight.boss.stats.take_damage(9999999, player)
	await create_timer(0.6).timeout
	_expect(log_.step_index("prova") == 2, "chefe caiu")
	qw.state_of("prova").nodes[0].interact(player)
	await process_frame
	_expect(panel.visible and panel.choices_box.get_child_count() == 3, "decisão com duas opções")
	panel.choices_box.get_child(0).pressed.emit()
	await process_frame
	_expect(log_.choice_of("prova") == "sim" and log_.step_index("prova") == 4, "decisão tomada, etapa alternativa pulada")
	panel._close()
	log_.finish_step("prova")
	_expect(log_.complete_quest("prova"), "entregue")
	await create_timer(0.6).timeout
	_expect(qw._memory_points.has("prova"), "luta pode ser revivida")
	qw._relive(db.steps("prova")[1])
	_expect(is_instance_valid(qw._memory) and qw._memory.boss.xp_reward == 0 and qw._memory.boss.roll_loot().is_empty(), "lembrança sem prêmio")
	world.load_map_now("overworld", "From_fin_prova")
	await _wait_frames(8)
	_expect(grid.world_to_cell(player.global_position) == Vector2i(5, 0), "volta ao lado da entrada")

func _save() -> void:
	_expect(saves.save_game(), "salvar")
	story.reset()
	_expect(saves.load_game(), "carregar")
	await _wait_frames(8)
	_expect(story.is_read("prova_placa") and not story.has_queen(), "crônicas no save")
	story.deserialize(null)
	_expect(not story.has_queen(), "save antigo sem serviços: trono vazio")
	log_._state["court_altarrubra_1"] = {"status": 3, "progress": 0, "step": 0}
	story.deserialize(null)
	_expect(story.has_queen() and root.get_node("Reputation").rank("court_altarrubra") == 1, "save antigo com serviços: Dahlia reina")
	story.reset()
	log_._state.erase("court_altarrubra_1")
	log_._state["trono_8"] = {"status": 3, "progress": 0, "step": 0}
	_expect(story.has_queen() and root.get_node("Reputation").rank("court_altarrubra") == 6, "trono restaurado vale o posto máximo")
	log_._state.erase("trono_8")
	for state in [false, true]:
		story.legacy_crown = state
		story.touch(true)
		await _wait_frames()
		_expect((_npc("court_altarrubra") != null) == state or not FileAccess.file_exists("res://data/cast/altarrubra.json"), "trono %s" % ("com Dahlia" if state else "vazio"))

## Peças e elenco pisam em chão alcançável e não se amontoam.
func _pieces_in_world() -> void:
	var seen := {}
	for id: String in story.lore():
		var e: Dictionary = story.entry(id)
		if e.has("cell") and String(e.get("map", "overworld")) == "overworld":
			_spot(id, Vector2i(int(e.cell[0]), int(e.cell[1])), seen)
	for id: String in load("res://scripts/world/story_world.gd").cast():
		var c: Dictionary = load("res://scripts/world/story_world.gd").cast()[id]
		if c.has("cell") and String(c.get("map", "overworld")) == "overworld":
			_around("elenco " + id, Vector2i(int(c.cell[0]), int(c.cell[1])))
	for id: String in load("res://scripts/world/finale_map.gd").all():
		var g: Dictionary = load("res://scripts/world/finale_map.gd").def(id).get("entrance", {})
		if not g.is_empty():
			_spot("entrada " + id, Vector2i(int(g.cell[0]), int(g.cell[1])), seen)

func _around(what: String, c: Vector2i) -> void:
	_expect([Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(d: Vector2i) -> bool: return grid.is_walkable(c + d)), "%s: %s isolado" % [what, c])

func _spot(what: String, c: Vector2i, seen: Dictionary) -> void:
	_expect(grid.is_walkable(c), "%s: célula %s bloqueada" % [what, c])
	_expect(not seen.has(c), "%s divide a célula com %s" % [what, seen.get(c)])
	seen[c] = what
	_around(what, c)

# ------------------------------------------------------------------ dados

func _cond(what: String, cond: Variant) -> void:
	for id: String in story.quests_in(cond):
		_expect(db.has_quest(id), "%s cita a missão %s" % [what, id])

func _data(finales: Script, casting: Script) -> void:
	var kinds: Dictionary = load("res://scripts/world/quest_point.gd").art().kinds
	var dialogues := root.get_node("DialogueDB")
	for id: String in story.lore():
		var e: Dictionary = story.entry(id)
		_expect(e.has("title") and e.get("lines") is Array and story.CATEGORIES.has(e.get("category")), "crônica %s incompleta" % id)
		_expect(e.has("cell") or e.has("when"), "crônica %s sem lugar nem condição" % id)
		_expect(kinds.has(e.get("kind", "tablet")), "crônica %s: arte %s" % [id, e.get("kind")])
		_expect(" ".join(e.get("lines", [])).length() <= 700, "crônica %s longa" % id)
		_cond("crônica " + id, e.get("when", ""))
	for id: String in casting.cast():
		var c: Dictionary = casting.cast()[id]
		_cond("elenco " + id, c.get("when", ""))
		_expect(c.has("over") or c.has("cell") and c.has("name") and c.has("look"), "elenco %s incompleto" % id)
		_expect(not c.has("dialogue") or dialogues.has_dialogue(c.dialogue), "elenco %s: diálogo %s" % [id, c.get("dialogue")])
		_expect(not c.has("look") or not load("res://scripts/visual/lpc_appearance.gd").entry("npcs", c.look).is_empty(), "elenco %s: aparência %s" % [id, c.get("look")])
	for id: String in dialogues.variants():
		_expect(dialogues.has_dialogue(id), "variante de um diálogo que não existe: %s" % id)
		for v: Dictionary in dialogues.variants()[id]:
			_cond("variante " + id, v.get("when", ""))
			_expect(v.get("lines", []) is Array and v.get("more", []) is Array, "variante %s: falas em lista" % id)
	for id: String in finales.all():
		_map(finales, id)

func _map(finales: Script, id: String) -> void:
	var d: Dictionary = finales.def(id)
	for key in ["name", "level", "legend", "rows", "boss_room", "entrance", "material"]:
		_expect(d.has(key), "%s sem %s" % [id, key])
	var width := String(d.rows[0]).length()
	for r: String in d.rows:
		_expect(r.length() == width, "%s: linhas de tamanhos diferentes" % id)
	for names: Variant in d.legend.values() + d.get("objects", {}).values():
		for n: String in (names if names is Array else [names]):
			_expect(finales.has_tile(n), "%s: tile %s" % [id, n])
	_expect(finales.mark(id, "S").x >= 0 and finales.mark(id, "X").x >= 0, "%s sem S ou X" % id)
	_cond(id, d.entrance.get("gate", ""))
	for g: Dictionary in d.get("gates", []) + d.get("props", []):
		_cond(id, g.get("when", ""))
	for s: Dictionary in d.get("spawners", []):
		_expect(not root.get_node("MobDB").get_mob(s.mob).is_empty(), "%s: criatura %s" % [id, s.mob])
		_expect(finales.place(id, s.at).x >= 0, "%s: marca %s" % [id, s.at])
