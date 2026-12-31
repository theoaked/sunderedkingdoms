extends "res://tools/check_menu_v8.gd"
## Localizador de objetivos, história principal e masmorras sem reposição:
##  - toda etapa com lugar ou alvo tem marcador no mapa dela e, de fora, uma
##    saída que leva até lá;
##  - em cada ponto de uma etapa `use`, o marcador aponta para um que falta
##    (ou para uma área que cobre todos);
##  - "Três runas mudas": as três runas aparecem, uma por vez;
##  - o "!" roxo (ciano na estrela caída) sai só para missões que levam a um final;
##  - masmorra: ninguém volta com o jogador dentro, nem ao sair e entrar antes
##    de dois dias do jogo; depois disso voltam, chefe incluído; o prazo vai no
##    save e o baú continua aberto.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_quest_markers.gd -- --save-path=<tmp>/

const DAYS_2 := 2880.0
var _qt: Script
var _wm: Node
var _grid: Node
var _log: Node
var _db: Node

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	_qt = load("res://scenes/ui/quest_target.gd")
	_wm = _g("WorldManager")
	_grid = _g("Grid")
	_log = _g("QuestLog")
	_db = _g("QuestDB")
	await _new_game("knight")
	_player().get_node("Stats").invulnerable = true
	await _check_runes()
	await _check_all_steps()
	_check_main()
	_check_names()
	await _check_dungeon()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_quest_markers: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _go(map_id: String) -> void:
	if _wm.current_map_id != map_id:
		_wm.load_map_now(map_id)
		await _wait(3)
	_player().get_node("Stats").invulnerable = true

func _cell_of(p: Dictionary) -> Vector2i:
	return Vector2i(int(p.cell[0]), int(p.cell[1]))

func _target(id: String) -> Dictionary:
	return _qt.find_target(self, id, _player().global_position)

func _check_runes() -> void:
	var id := "three_mute_runes"
	_log._state = {"inicio_carta": DONE}
	_check(_log.start_quest(id), "runas: aceite")
	var points: Array = _log.objective(id).points
	for i in points.size():
		await _wait(20)
		var m: Dictionary = _target(id)
		_check(not m.has("radius") and _grid.cell_distance(_grid.world_to_cell(m.pos), _cell_of(points[i])) <= 2, "runas: marcador na %dª runa" % (i + 1))
		_check(_log.use_point(id, i).is_empty(), "runas: %dª desperta" % (i + 1))
	_check(_log.get_status_string(id) == "completable", "runas: concluída")
	_log.deserialize({})

## Põe a missão direto na etapa, sem passar pelas anteriores.
func _put(id: String, step: int, done: Array = []) -> void:
	_log._state = {id: {"status": 1, "progress": done.size(), "step": step, "done": done}}
	_log.step_changed.emit(id)

func _check_all_steps() -> void:
	var by_map := {}
	for id: String in _db.all_ids():
		var steps: Array = _db.steps(id)
		for i in steps.size():
			var map_id := String(steps[i].get("map", _db.get_quest(id).get("marker_map", "overworld")))
			by_map.get_or_add(map_id, []).append([id, i])
	var seen := 0
	# De fora: a entrada do mapa da etapa.
	await _go("overworld")
	for map_id: String in by_map:
		if map_id == "overworld":
			continue
		for e: Array in by_map[map_id]:
			_put(e[0], e[1])
			var m := _target(e[0])
			_check(m.get("kind") == "exit" and m.node.target_map == map_id, "%s etapa %d: entrada de %s (%s)" % [e[0], e[1] + 1, map_id, m.get("kind", "nada")])
	for map_id: String in by_map:
		await _go(map_id)
		for e: Array in by_map[map_id]:
			var id: String = e[0]
			var step: Dictionary = _db.steps(id)[e[1]]
			var at := "%s etapa %d (%s)" % [id, e[1] + 1, step.type]
			_put(id, e[1])
			seen += 1
			if step.type == "use":
				_check_points(id, e[1], step, at)
				continue
			# Dormir, vender, equipar: não há um lugar só.
			if step.type == "event" and not (step.has("cell") or step.has("mob") or step.has("target")):
				continue
			# Quem só está no mundo em certa parte da história não é visto daqui.
			if _target(id).is_empty() and step.get("target", "") in _cast_only():
				continue
			_check(not _target(id).is_empty(), at + ": tem marcador")
	_log.deserialize({})
	print("etapas conferidas: %d" % seen)
	await _go("overworld")

func _check_points(id: String, index: int, step: Dictionary, at: String) -> void:
	var left := range(step.points.size())
	var done: Array = []
	for k in _log.total_of(step):
		_put(id, index, done.duplicate())
		var m := _target(id)
		if m.is_empty():
			_check(false, "%s: sem marcador com %d feitos" % [at, k])
			return
		var here: Vector2i = _grid.world_to_cell(m.pos)
		var hit := -1
		if m.has("radius"):
			for p: Dictionary in step.points:
				_check(Vector2(here).distance_to(_cell_of(p)) <= m.radius, "%s: a área cobre todos os pontos" % at)
			hit = left[0]
		else:
			for i: int in left:
				if here == _cell_of(step.points[i]):
					hit = i
			_check(hit >= 0 and (not step.get("ordered", false) or hit == k), "%s: marcador em um ponto que falta (%d feitos)" % [at, k])
		if hit < 0:
			return
		left.erase(hit)
		done.append(hit)

func _cast_only() -> Array:
	var out: Array = []
	for c: Dictionary in load("res://scripts/world/story_world.gd").cast().values():
		if c.has("when") and c.has("npc"):
			out.append(c.npc)
		if c.has("when") and c.has("over"):
			out.append(c.over)
	return out

const OPENING := ["inicio_eixo", "inicio_ratos", "inicio_carta", "inicio_montaria"]
const DONE := {"status": 3, "progress": 0, "step": 0}

## Quem dá missão ou vende tem nome próprio, não só o ofício.
func _check_names() -> void:
	var trades := ["Vendedor", "Aldeã", "Aldeão", "Ferreiro", "Curandeira", "Guarda", "Mestre Arcano", "Guarda do Sol",
		"Armaduras", "Itens mágicos", "Guilda", "Intendente da corte", "Intendente da guilda"]
	var seen := 0
	for npc: Node in get_nodes_in_group("npc"):
		if _db._by_giver.has(npc.npc_id) or not npc.shop_id.is_empty():
			seen += 1
			_check(not npc.npc_name in trades, "%s tem nome (%s)" % [npc.npc_id, npc.npc_name])
	_check(seen > 100, "%d personagens com missão ou loja" % seen)
	for id: String in root.get_node("Reputation").factions():
		_check(not root.get_node("Reputation").quartermaster(id).is_empty(), "intendente de " + id)

func _check_main() -> void:
	var main: Array = _db.all_ids().filter(func(id: String) -> bool: return not _db.story_line(id).is_empty())
	print("história principal: %d missões" % main.size())
	for id: String in main:
		_check((_db.story_line(id) == "star") == (id.begins_with("star_") or id in OPENING or id == "three_mute_runes"), id + ": cor da linha")
	for id in OPENING + ["three_mute_runes", "star_1", "star_10_home", "star_10_sleep", "trono_1", "trono_8", "court_bastiao_1", "market_guilda_solmorto_1", "final_court_altarrubra"]:
		_check(id in main, id + " é da história principal")
	for id in ["morning_scale", "grave_flowers", "inicio_folego", "inicio_trocas", "mundo_mesa", "after_wall"]:
		_check(_db.has_quest(id) and not id in main, id + " é secundária")
	var layer: Script = load("res://scenes/ui/nameplate_layer.gd")
	_check(layer.npc_quest_icon("lia") == "!" and layer.npc_story("lia") == "main", "Leah tem o ! da história principal")
	# Da carroça às runas: cada missão abre a seguinte, e a carta acaba com o mestre.
	_log._state = {}
	_check(_log.is_available("inicio_eixo") and not _log.is_available("three_mute_runes"), "a história começa pela carroça")
	_check(_db.get_quest("inicio_carta").end_npc_id == _db.get_quest("three_mute_runes").giver_npc_id, "quem recebe a carta oferece as runas")
	_log._state = {"inicio_carta": DONE}
	_check(_log.is_available("three_mute_runes"), "a carta abre as três runas")
	_log._state = {"inicio_eixo": DONE, "inicio_ratos": DONE, "inicio_carta": DONE, "inicio_montaria": DONE, "three_mute_runes": DONE}
	layer._icons.clear()
	_check(layer.npc_story("mage_trainer") == "star", "o Mestre Arcano tem o ! da estrela caída")
	var icons: Array = load("res://scenes/ui/map_icons.gd").points(self, "overworld", false)
	var kinds := {}
	for p: Dictionary in icons:
		kinds[p.quest] = int(kinds.get(p.quest, 0)) + 1
	print("ícones de missão no mapa: ", kinds)
	_check(kinds.get("star", 0) == 1 and kinds.get("main", 0) > 0 and kinds.get("available", 0) > 0, "os três ! aparecem no mapa")
	_log.deserialize({})

# --- masmorra --------------------------------------------------------------------

func _alive() -> int:
	return get_nodes_in_group("enemy_spawner").filter(func(sp: Node) -> bool: return sp.availability().state == "alive").size()

func _check_dungeon() -> void:
	await _go("crypt")
	await _wait(5)
	var total := get_nodes_in_group("enemy_spawner").size()
	_check(total > 0 and _alive() == total, "cripta: %d de %d vivos" % [_alive(), total])
	for sp: Node in get_nodes_in_group("enemy_spawner"):
		sp.get_current().get_node("Stats").take_damage(999999, _player())
	# A queda do chefe enche o baú; aberto depois dela, fica aberto.
	_wm.mark_chest_opened("crypt_reward")
	Engine.time_scale = 10.0
	await create_timer(20.0).timeout
	Engine.time_scale = 1.0
	_check(_alive() == 0 and get_nodes_in_group("enemy_spawner").all(func(sp: Node) -> bool: return sp.get_current() == null), "cripta: vazia depois da luta")
	# O prazo vence com o jogador dentro: ninguém aparece.
	var saved: Dictionary = _wm.pending_respawns.duplicate()
	_check(saved.size() == total and saved.values().all(func(t: float) -> bool: return absf(t - _wm.play_time - DAYS_2) < 60.0), "cripta: dois dias de prazo para todos, chefe incluído")
	_g("GameClock").advance(50.0)
	await _wait(60)
	_check(_alive() == 0, "cripta: ninguém volta com o jogador dentro")
	_wm.pending_respawns = saved
	# Sair e entrar cedo, com a missão do chefe ainda por fazer.
	_put("crypt_warrior", 0)
	await _go("overworld")
	var m: Array = _qt.tracked_markers(self, _player().global_position)
	_check(m.size() == 1 and String(m[0].notice).begins_with("Reposição em ~"), "a entrada avisa que o chefe ainda não voltou")
	await _go("crypt")
	await _wait(5)
	_check(_alive() == 0, "cripta: continua vazia ao voltar cedo")
	# O save guarda o prazo.
	_check(_g("SaveSystem").save_game(), "salvar na cripta")
	_wm.pending_respawns.clear()
	_check(_g("SaveSystem").load_game(), "carregar na cripta")
	await _wait(8)
	_check(_wm.current_map_id == "crypt" and _alive() == 0, "cripta: vazia depois de carregar")
	# Dois dias depois.
	await _go("overworld")
	_g("GameClock").advance(49.0)
	await _go("crypt")
	await _wait(5)
	_check(_alive() == total, "cripta: dois dias depois, %d de %d de volta" % [_alive(), total])
	_check(_wm.is_chest_opened("crypt_reward"), "baú aberto não enche de novo")
	await _go("overworld")
