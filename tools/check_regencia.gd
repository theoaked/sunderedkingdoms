extends "res://tools/check_quest_content.gd"
## Quem governa Altarrubra: na regência Bertram ocupa a cadeira do degrau, a
## corte não oferece missões, não vende e não assina escritura; restaurado o
## trono, tudo abre no posto 6. E os dois tipos de save antigo.
## Godot --headless --path . --script res://tools/check_regencia.gd -- --save-path=<pasta temporária>/ [--shots=<pasta>]

const COURT := "court_altarrubra"
const CASES := ["court_altarrubra_1", "court_altarrubra_2", "court_altarrubra_3", "court_altarrubra_4", "court_altarrubra_5", "court_altarrubra_6"]
var story: Node
var rep: Node
var homes: Node
var deed: Script

func _files() -> Array:
	return []

func _check_data(_ids: Array) -> void:
	pass

func _in_order(_ids: Array) -> Array:
	return ["contratos"]

func _play(_id: String) -> void:
	Engine.time_scale = 1.0
	story = root.get_node("Story")
	rep = root.get_node("Reputation")
	homes = root.get_node("Housing")
	deed = load("res://scripts/world/house_deed.gd")
	await _regency()
	await _stages()
	await _crowned()
	await _old_saves()
	_reachable_people()

func _sync() -> void:
	story.touch(true)
	await _wait_frames()

func _page(npc_id: String) -> String:
	_expect(await _talk(npc_id), "falar com %s" % npc_id)
	return panel.lines_label.text

func _shops(npc_id: String) -> bool:
	return root.get_node("DialogueDB").get_dialogue(_npc(npc_id).dialogue_id).choices.any(func(c: Dictionary) -> bool: return c.action == "open_shop")

func _ranks_text() -> String:
	var tab: Node = current_scene.find_child("RanksTab", true, false)
	tab.on_tab_shown()
	tab._show_faction(COURT)
	var out := ""
	for l: Node in tab._details.find_children("*", "", true, false):
		if l is Label or l is RichTextLabel:
			out += l.text + "\n"
	return out

func _regency() -> void:
	_expect(not story.has_queen() and rep.rank(COURT) == 0, "partida nova: trono vazio, posto 0")
	var count := _npc("beltrao")
	_expect(count != null and _npc(COURT) == null, "Bertram no lugar da rainha")
	var seat := Vector2i(329, -42)
	_expect(count != null and grid.world_to_cell(count.position) == seat and not grid.is_walkable(seat), "um degrau abaixo do trono, e a cadeira ocupa a célula")
	for id: String in CASES:
		_expect(not log_.is_available(id) and not log_.start_quest(id), "%s fechada" % id)
	var text := await _page("beltrao")
	_expect(not _labels().any(func(l: String) -> bool: return l.contains("missão") or l.contains("Missão") or l.contains("Comprar a casa")), "Bertram não oferece serviço nem casa (%s)" % str(_labels()))
	await _press("Quero servir")
	_expect(panel.lines_label.text.contains("Estamos sem espaços para meros mercenários"), "a recusa do livro")
	await _shot("regencia_corte")
	_expect(not _shops("rank_" + COURT), "tesouro fechado")
	text = await _page("rank_" + COURT)
	_expect(text.contains("selo do regente"), "o intendente explica")
	_expect(not homes.can_buy("altarrubra") and deed.sign_text("altarrubra").contains("regente"), "escritura fechada, com placa")
	_expect(not homes.can_buy("bastiao") and deed.sign_text("bastiao").contains("Aldren"), "outras cidades não mudam")
	text = _ranks_text()
	_expect(text.contains("Bertram") and text.contains("Livro fechado") and not text.contains("Dahlia"), "aba Ranks sem a rainha")
	for n in get_nodes_in_group("npc"):
		if String(n.get_meta("place", "")) == "altarrubra":
			var page: Dictionary = root.get_node("DialogueDB").get_dialogue(n.dialogue_id)
			_expect(not " ".join(page.get("lines", [])).to_lower().contains("rainha mandou"), "%s não fala de rainha no trono" % n.npc_id)
	_expect(log_.is_available("trono_1") and _npc("lia") != null, "Leah espera no forno")
	_expect(log_.is_available("market_guilda_altarrubra_1"), "a guilda recebe gente")
	await _close()

## A missão muda quem está no salão.
func _stages() -> void:
	for i in 6:
		_mark_done("trono_%d" % (i + 1))
	log_._state["trono_7"] = {"status": 1, "progress": 0, "step": 1}
	await _sync()
	_expect(_npc("audiencia_juiz") != null and _npc("altarrubra_juiz") == null, "o juiz está no salão, não na rua")
	await _shot("regencia_audiencia")
	log_._state["trono_7"].step = 7
	await _sync()
	_expect(_npc("beltrao") != null and _npc("beltrao").dialogue_id == "beltrao_caido_greet", "Bertram no chão")
	log_._state["trono_7"].step = 9
	await _sync()
	_expect(_npc("beltrao") == null and _npc(COURT) == null and grid.is_walkable(Vector2i(329, -42)), "salão sem ninguém")
	_mark_done("trono_7")
	log_._state["trono_8"] = {"status": 1, "progress": 0, "step": 5}
	await _sync()
	_expect(_npc("lia") == null and not story.has_queen(), "Leah saiu de Trigal; ainda não jurou")

func _crowned() -> void:
	log_._state["trono_8"] = {"status": 2, "progress": 0, "step": 5}
	await _sync()
	_expect(_npc(COURT) != null and _npc("beltrao") == null, "Dahlia no trono")
	_expect(not homes.can_buy("altarrubra"), "a casa espera o juramento")
	_mark_done("trono_8")
	await _sync()
	_expect(rep.rank(COURT) == 6 and rep.rank_name(COURT, 6) == "Herói" and is_equal_approx(rep.discount("altarrubra"), 0.15), "Herói, posto 6, com os privilégios")
	_expect(rep.free_room("altarrubra") and root.get_node("ShopDB").get_shop("rank_" + COURT).stock.size() == rep.stock(COURT).size(), "quarto de graça e tesouro inteiro")
	_expect(_shops("rank_" + COURT), "o intendente vende")
	_expect(homes.can_buy("altarrubra") and deed.sign_text("altarrubra").contains("Rainha Dahlia"), "a casa está à venda, sem exigir os casos")
	_expect(log_.is_available(CASES[0]) and not log_.is_available(CASES[1]), "os casos abrem em ordem")
	await _page(COURT)
	_expect(_labels().any(func(l: String) -> bool: return l.contains("Comprar a casa")) and _labels().any(func(l: String) -> bool: return l.contains("Segundo Prato")), "casa e convite na conversa (%s)" % str(_labels()))
	await _shot("rainha_corte")
	_expect(not root.get_node("QuestDB").reward_text(CASES[0]).contains("reputação"), "caso opcional não promete posto")
	_expect(not log_.is_available("trono_memoria"), "quem viveu não ouve de novo")
	var text := _ranks_text()
	_expect(text.contains("Herói de Altarrubra") and text.contains("Opcional"), "aba Ranks com casos opcionais")
	_expect(story.check(load("res://scripts/world/finale_map.gd").def("fin_segundo_prato").entrance.gate), "a escada do forno abre")
	await _close()

func _old_saves() -> void:
	# Save anterior, com serviços: Dahlia reina, posto preservado, lembrança opcional.
	log_.deserialize({})
	_mark_done(CASES[0])
	_mark_done(CASES[1])
	story.deserialize(null)
	await _wait_frames()
	_expect(story.has_queen() and rep.rank(COURT) == 2 and homes.can_buy("altarrubra"), "save antigo com serviços: tudo como estava")
	_expect(log_.is_available(CASES[2]) and not log_.is_available("trono_1"), "os casos seguem; o trono vazio não volta")
	await _page(COURT)
	_expect(_labels().any(func(l: String) -> bool: return l.contains("O tempo em que fui Leah")), "Dahlia oferece a lembrança (%s)" % str(_labels()))
	_mark_done("trono_memoria")
	_expect(rep.rank(COURT) == 6, "ouvir a história reconhece o Herói")
	# Save anterior, sem serviços: começa vazio.
	await _close()
	log_.deserialize({})
	story.deserialize(null)
	await _wait_frames()
	_expect(not story.has_queen() and _npc("beltrao") != null and not log_.is_available("trono_memoria"), "save antigo sem serviços: trono vazio")

## A pé da rua até cada pessoa, crônica e entrada desta frente.
func _reachable_people() -> void:
	var goals := {}
	for file in ["res://data/cast/altarrubra.json", "res://data/lore/altarrubra.json"]:
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
		for id: String in all:
			if all[id].has("cell") and not all[id].has("map"):
				goals[id] = Vector2i(int(all[id].cell[0]), int(all[id].cell[1]))
	for id in ["fin_segundo_prato", "fin_fornos_fome"]:
		var c: Array = load("res://scripts/world/finale_map.gd").def(id).entrance.cell
		goals[id] = Vector2i(int(c[0]), int(c[1]))
	var seen := {}
	for start: Array in [[Vector2i(361, -10), Rect2i(300, -80, 125, 150)], [Vector2i(229, -122), Rect2i(200, -150, 65, 60)], [Vector2i(546, -55), Rect2i(515, -78, 75, 62)]]:
		var queue: Array = [grid.nearest_free(start[0], player)]
		seen[queue[0]] = true
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if not seen.has(c + d) and start[1].has_point(c + d) and grid.is_walkable(c + d):
					seen[c + d] = true
					queue.append(c + d)
	for id: String in goals:
		var c: Vector2i = goals[id]
		_expect([Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(d: Vector2i) -> bool: return seen.has(c + d)), "%s: não se chega a %s a pé" % [id, c])
