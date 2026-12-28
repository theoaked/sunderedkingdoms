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
