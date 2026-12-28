extends "res://tools/check_quest_content.gd"
## Só data/quests/final_bastiao.json, uma vez por caminho: as duas decisões de
## cada final e as rotas que dependem do conselho da madeira e de Bia.

## [missão, decisões antigas, opção da etapa de escolha ou decisão]
const RUNS := [
	["final_court_bastiao", {"court_bastiao_4": ""}, "vigilia"],
	["final_court_bastiao", {"court_bastiao_4": "cortar"}, "fechar"],
	["final_court_bastiao", {"court_bastiao_4": "poupar"}, "vigilia"],
	["canil_apitos", {}, "ficar"],
	["final_guilda_bastiao", {"canil_apitos": "ficar"}, "inteiro"],
	["canil_apitos", {}, "conduzir"],
	["final_guilda_bastiao", {"canil_apitos": "conduzir"}, "coberto"],
]
var _last := false

func _play(id: String) -> void:
	if id == "final_guilda_bastiao":
		_question()
	for run: Array in RUNS:
		if run[0] != id:
			continue
		# O canil depende de como a missão anterior acabou.
		for other: String in ["canil_apitos", "final_guilda_bastiao", "final_court_bastiao"]:
			log_._state.erase(other)
		for r: String in run[1]:
			_mark_done(r)
			log_._state[r]["choice"] = run[1][r]
		var story := root.get_node("Story")
		story.touch(true)
		await _wait_frames(6)
		DECISIONS[id] = run[2]
		_last = run[2] == "ficar"
		if id == "final_guilda_bastiao":
			_mark_done("canil_apitos")
			log_._state["canil_apitos"]["choice"] = run[1]["canil_apitos"]
		var before := failures
		await _play_once(id)
		_expect(log_.choice_of(id) == run[2], "%s: ficou com a decisão %s" % [id, run[2]])
		await _wait_frames(6)
		_after(id, run[2])
		print("  %s · %s: %s" % [id, run[2], "ok" if failures == before else "FALHOU"])

func _play_once(id: String) -> void:
	await super._play(id)

func q_has_reward_for(_id: String, _step: Dictionary) -> bool:
	return _last

## A pergunta do dia: uma resposta certa por dia, e só uma tentativa.
func _question() -> void:
	var ask: Script = load("res://scripts/finales/bia_pergunta.gd")
	var before: float = clock.minutes
	for d in 7:
		clock.minutes = (100 + d) * 1440.0 + 600.0
		var right: int = (clock.day() + 6) % 7
		var args: Array = ask.page(null).choices.filter(func(c: Dictionary) -> bool: return c.has("arg")).map(func(c: Dictionary) -> int: return c.arg)
		_expect(args.size() == 3 and args.count(right) == 1, "pergunta do dia %d: %s" % [d, args])
		ask.choose(null, right if d % 2 == 0 else (right + 1) % 7)
		_expect(ask.page(null).choices.size() == 1 and String(ask.page(null).lines[0]).begins_with("É você" if d % 2 == 0 else "Errou"), "resposta do dia %d" % d)
	clock.minutes = before

## O mundo muda conforme a decisão: elenco e lembrança.
func _after(id: String, option: String) -> void:
	var story := root.get_node("Story")
	var casting: Dictionary = load("res://scripts/world/story_world.gd").cast()
	var expected: Dictionary = {
		"vigilia": ["bastiao_quiteria_estrada", "bastiao_quiteria_patio", "bastiao_lembranca_roda_vigilia"],
		"fechar": ["bastiao_quiteria_patio", "bastiao_quiteria_estrada", "bastiao_lembranca_roda_fechada"],
		"inteiro": ["bastiao_viuva", "bastiao_viuva_coberta", "bastiao_lembranca_talha_inteiro"],
		"coberto": ["bastiao_viuva_coberta", "bastiao_viuva", "bastiao_lembranca_talha_coberto"],
	}
	if not expected.has(option):
		return
	var e: Array = expected[option]
	_expect(story.check(casting[e[0]].when), "%s: %s aparece" % [id, e[0]])
	_expect(not story.check(casting[e[1]].when), "%s: %s fica fora" % [id, e[1]])
	_expect(story.check(story.entry(e[2]).when), "%s: lembrança %s" % [id, e[2]])
