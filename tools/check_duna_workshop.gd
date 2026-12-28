extends "res://tools/check_menu_v8.gd"
## Oficina de Duna Partida (docs/historico/planos/expansao-mundo-e-cacadas.md, seção 8):
##  - Baltar (market_couro_duna) atende em Duna; David assume o Bastião;
##  - 70, 80 e 100 espaços, com reforços comprados em cidades diferentes;
##  - com 80 espaços, os outros coureiros indicam Duna e só Baltar tem o contrato;
##  - saves antigos: missão aceita, bolsa na mochila, bolsa no banco e entrega feita.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_duna_workshop.gd -- --save-path=<tmp>/ [--shots=<pasta>]

const SAVES := "res://evidencias/expansao_mundo/passo_1/saves/"
const QUEST := "crow_satchel"
const BAG := "folded_satchel"
const MASTER := "market_couro_duna"
const OTHERS := ["bastiao", "altarrubra", "porto_bruma", "solmorto", "fortefrio"]
var _log: Node
var _wm: Node
var _panel: Node
var _target: Script

func _run() -> void:
	var saves := _g("SaveSystem")
	if saves.is_default_path():
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_shots)
	_log = _g("QuestLog")
	_wm = _g("WorldManager")
	_target = load("res://scenes/ui/quest_target.gd")
	await _new_game("knight")
	_panel = _main.get_node("DialoguePanel")
	_check_data()
	_check_place()
	await _check_shop()
	await _check_contract()
	await _check_old_saves()
	saves.delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_duna_workshop: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- util ----------------------------------------------------------------------

func _inv() -> Node:
	return _player().get_node("Inventory")

func _npc(id: String) -> Node2D:
	for n in get_nodes_in_group("npc"):
		if n.npc_id == id:
			return n
	return null

## Abre a conversa e devolve o texto mostrado.
func _talk(id: String) -> String:
	_panel._close()
	_npc(id).interact(_player())
	return _panel.lines_label.text

func _choices() -> Array:
	return _panel.choices_box.get_children().map(func(b): return b.text).filter(
		func(c: String) -> bool: return not c.contains("O forro de Baltar"))

func _press(i := 0) -> void:
	_panel.choices_box.get_child(i).pressed.emit()

func _dest() -> Dictionary:
	return _target.find_target(self, QUEST, _player().global_position)

# --- dados e lugar ----------------------------------------------------------------

func _check_data() -> void:
	var q: Dictionary = _g("QuestDB").get_quest(QUEST)
	_check(q.giver_npc_id == MASTER and q.return_to.contains("Duna Partida") and q.description.contains("Duna Partida"), "missão aponta para Duna")
	_check(String(_g("ItemDB").get_item(BAG).description).contains("Duna Partida"), "descrição da bolsa")
	# Nenhuma fala, missão ou item ainda põe Baltar no Bastião.
	for file in ["dialogues", "quests", "items"]:
		var stale := Array(FileAccess.get_file_as_string("res://data/%s.json" % file).split("\n")).filter(func(l: String): return l.contains("Baltar") and l.contains("Bastião"))
		_check(stale.is_empty(), "%s: %s" % [file, stale])
	for id in ["market_couro_bastiao", MASTER]:
		var look: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/appearance.json")).npcs.get(id, {})
		_check(not look.is_empty() and load("res://assets/chars/%s.png" % look.layers[0]) != null, "arte de " + id)

func _check_place() -> void:
	var grid := _g("Grid")
	if _npc(MASTER) == null:
		# Mundo ainda sem o NPC: põe um à mão na praça de Duna.
		print("AVISO: Baltar não está no mundo gerado; instanciado à mão")
		var made: Node2D = load("res://scenes/npcs/npc.tscn").instantiate()
		made.npc_id = MASTER
		made.npc_name = "Coureiro Baltar"
		made.dialogue_id = MASTER
		made.position = _npc("duna_pastora").position + Vector2(96, 0)
		_wm.get_current_map().add_child(made)
	_check(_npc(MASTER).npc_name == "Coureiro Baltar", "Baltar em Duna")
	_check(_npc("market_couro_bastiao").npc_name.contains("David"), "David no Bastião")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	var plaza := Vector2i.ZERO
	for s: Dictionary in layout.settlements:
		if s.id == "duna":
			plaza = Vector2i(s.cell[0], s.cell[1])
	var start: Vector2i = grid.nearest_free(plaza, null, 6)
	for id in [MASTER, "duna_pastora", "duna_mercador"]:
		var at: Vector2i = grid.cell_of(_npc(id))
		_check(grid.cell_distance(at, plaza) <= 20, "%s dentro da vila" % id)
		var reached := false
		for d in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			var path: Array = grid.find_path(start, at + d, null, true)
			reached = reached or (not path.is_empty() and path.back() == at + d)
		_check(reached, "caminho até " + id)

# --- reforços ------------------------------------------------------------------------

func _buy(id: String) -> void:
	var before: int = _inv().slots.size()
	_talk(id)
	_press()
	_check(_inv().slots.size() == before, "%s: confirma antes de cobrar" % id)
	_press()
	_check(_inv().slots.size() == before + 10, "%s: mais dez espaços" % id)

func _check_shop() -> void:
	var inv := _inv()
	inv.add_item("gold_coin", 45000)
	for city in ["fortefrio", "solmorto", "altarrubra", "porto_bruma"]:
		_buy("market_couro_" + city)
	_buy(MASTER)
	_check(inv.slots.size() == 70, "70 espaços somados em cinco cidades")
	_check(not _log.is_available(QUEST) and not _log.start_quest(QUEST), "contrato fechado com 70")
	_check(_choices()[0].contains("Ampliar mochila"), "Baltar vende o último reforço")
	_check(_talk("market_couro_bastiao").contains("Baltar seguiu com as caravanas"), "David explica a mudança")
	_check(_npc("market_couro_bastiao").get_interact_label() == "Ampliar mochila", "rótulo da compra")
	_buy("market_couro_bastiao")
	_check(inv.slots.size() == 80 and inv.gold == 2000 and not inv.expand_bag(), "limite de 80, seis compras")
	await _wait(1)

func _check_hints(piece: String, what: String) -> void:
	for city in OTHERS:
		var text := _talk("market_couro_" + city)
		_check(text.contains("Duna Partida") and text.contains(piece) and _choices().size() == 1, "%s: %s indica Duna" % [what, city])
	_panel._close()

func _check_contract() -> void:
	var inv := _inv()
	_check_hints("última costura", "80 espaços")
	var plates: Script = load("res://scenes/ui/nameplate_layer.gd")
	_check(plates.npc_quest_icon(MASTER) == "!" and plates.npc_quest_icon("market_couro_bastiao") == "", "marcador só em Baltar")
	if not _shots.is_empty():
		_player().global_position = _npc(MASTER).global_position + Vector2(0, 32)
		_player().grid_sync()
		root.get_camera_2d().reset_smoothing()
		await create_timer(2.5).timeout
		await _shot("duna.png")
	_check(_talk(MASTER).contains("caravanas"), "gancho do roteiro")
	if not _shots.is_empty():
		await _wait(3)
		await _shot("duna_contrato.png")
	_press()
	_check(_log.get_status_string(QUEST) == "active", "contrato aceito")
	_check_hints("Barão Corvo", "missão ativa")
	var boss = load("res://scripts/enemies/enemy.gd").new()
	boss.enemy_id = "barao_corvo"
	_check(boss.roll_loot().any(func(e): return e.item_id == BAG), "saque garantido")
	inv.add_item(BAG, 1)
	_check(_dest().get("node") == _npc(MASTER), "marcador leva a Duna")
	_deliver("partida nova")
	_check(not boss.roll_loot().any(func(e): return e.item_id == BAG), "chefe não repete a bolsa")
	boss.free()
	for city in OTHERS:
		_check(_talk("market_couro_" + city).contains("dobra do Corvo"), "100 espaços: " + city)
	_panel._close()

func _deliver(what: String) -> void:
	_check_hints("Bolsa das Mil Dobras", what)
	_talk(MASTER)
	_check(_choices()[0].contains("Entregar"), what + ": entrega disponível")
	_press()
	var inv := _inv()
	_check(inv.slots.size() == 100 and _log.get_status_string(QUEST) == "completed", what + ": 100 espaços")
	_check(not inv.has_item(BAG) and not inv.bank.has(BAG), what + ": bolsa entregue")
	_check_done(what)

func _check_done(what: String) -> void:
	var text := _talk(MASTER)
	_check(text == _g("DialogueDB").get_dialogue(MASTER).thanks and _choices().size() == 1, what + ": agradecimento sem nova oferta")
	_check(not _log.complete_quest(QUEST) and not _log.start_quest(QUEST) and not _inv().expand_bag(), what + ": recompensa única")
	_inv().fit_special_bag()
	_check(_inv().slots.size() == 100, what + ": continua em 100")
	_panel._close()

# --- saves antigos ----------------------------------------------------------------------

func _load_old(id: String, change := Callable()) -> void:
	var saves := _g("SaveSystem")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(SAVES + id + ".json")))
	if change.is_valid():
		change.call(data)
	var f := FileAccess.open(saves.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	_check(saves.load_game(), id + " carrega")
	await _wait(4)
	if _wm.current_map_id != "overworld":
		if _log.get_status_string(QUEST) == "completable":
			_check(_dest().get("kind") == "exit", id + ": marcador na saída da masmorra")
		_wm.load_map_now("overworld")
		await _wait(4)
	if _npc(MASTER) == null:
		_check_place()

func _reload(what: String) -> void:
	var saves := _g("SaveSystem")
	_check(saves.save_game() and saves.load_game(), what + ": salva e recarrega")
	await _wait(4)
	_check(_inv().slots.size() == 100 and _log.get_status_string(QUEST) == "completed", what + ": 100 após recarregar")
	_check_done(what + " recarregado")

func _check_old_saves() -> void:
	await _load_old("praca_60")
	_check(_inv().slots.size() == 60 and _talk(MASTER).contains("de 60 para 70"), "save com 60 continua comprando")
	await _load_old("oficina_80")
	_check_hints("última costura", "save com 80")
	_talk(MASTER)
	_check(_choices()[0].contains("Aceitar missão"), "save com 80: Baltar oferece")
	# Missão aceita no Bastião, antes da mudança.
	await _load_old("campo_80_ativa")
	_check_hints("Barão Corvo", "aceita antes")
	_check(_talk(MASTER).contains("0 / 1") and _choices().size() == 1, "aceita antes: Baltar reconhece")
	_panel._close()
	_inv().add_item(BAG, 1)
	_deliver("aceita antes")
	# Bolsa já na mochila.
	await _load_old("forte_80_bolsa")
	_check(_log.get_status_string(QUEST) == "completable" and _dest().get("node") == _npc(MASTER), "bolsa coletada: marcador em Duna")
	_deliver("bolsa coletada")
	await _reload("bolsa coletada")
	# Bolsa guardada no banco: retirar basta.
	await _load_old("forte_80_bolsa", func(d: Dictionary):
		var bag: Dictionary = d.player.inventory
		bag.slots = bag.slots.filter(func(s): return s.item_id != BAG)
		bag.bank = {BAG: 1}
		d.quests.quests[QUEST] = {"status": 1, "progress": 0})
	_check(_log.get_status_string(QUEST) == "active" and _inv().bank.has(BAG), "bolsa no banco")
	_check_hints("no seu banco", "bolsa no banco")
	var goal: Dictionary = load("res://scenes/ui/quest_target.gd").find_target(self, QUEST, _player().global_position)
	_check(goal.get("node") != null and (String(goal["node"].get("npc_id")).begins_with("market_banco_") or goal["kind"] == "exit"), "bolsa no banco: marcador leva ao cofre (%s)" % goal.get("kind", "nada"))
	_check(_talk(MASTER).contains("no seu banco") and _choices().size() == 1, "bolsa no banco: Baltar avisa")
	_panel._close()
	_check(_inv().withdraw(BAG) and _log.get_status_string(QUEST) == "completable", "retirar conclui o objetivo")
	_deliver("bolsa do banco")
	# Entrega feita no Bastião.
	await _load_old("oficina_100_concluida")
	_check(_inv().slots.size() == 100, "entrega antiga: 100 espaços")
	_check_done("entrega antiga")
	await _reload("entrega antiga")
