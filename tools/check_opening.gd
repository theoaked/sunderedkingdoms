extends "res://tools/check_save_menu.gd"
## Joga o começo como um jogador: "Novo jogo" no menu, o vilarejo, as seis
## missões de data/quests/inicio.json e a caminhada até o Bastião, com as
## ações do teclado, sem pular etapa, sem invulnerabilidade e no nível 1.
## Confere também a morte antes da cidade e salvar/carregar no meio.
## Godot --headless --path . --script res://tools/check_opening.gd -- --save-path=<pasta temporária>/ [--shots=<pasta>]
## As variantes check_opening_<arquétipo>.gd jogam outros personagens.

const SPEED := 5.0
const DIRS := {"move_left": Vector2i.LEFT, "move_right": Vector2i.RIGHT, "move_up": Vector2i.UP, "move_down": Vector2i.DOWN}
const START := Vector2i(-115, 105)
const VILLAGE := Vector2i(-115, 97)
const CITY := Vector2i(0, 0)

var ok := 0
var deaths := 0
var lowest := 1.0
var potions := 0
var player: Node2D
var grid: Node
var log_: Node
var fog: Node
var world: Node
var panel: Node

func _expect(cond: bool, text: String) -> bool:
	if cond:
		ok += 1
	else:
		failures += 1
		print("FALHOU: ", text)
		if failures > 5:
			print("muitas falhas: parou")
			quit(1)
	return cond

func _who() -> String:
	var tail: String = get_script().resource_path.get_file().get_basename().trim_prefix("check_opening").trim_prefix("_")
	return tail if not tail.is_empty() else "knight"

func _bind() -> void:
	player = current_scene.get_node("Player")
	panel = current_scene.get_node("DialoguePanel")

func _run() -> void:
	if not _prepare():
		return
	grid = root.get_node("Grid")
	log_ = root.get_node("QuestLog")
	fog = root.get_node("MapFog")
	world = root.get_node("WorldManager")
	Engine.max_physics_steps_per_frame = 40
	await _start()
	var began: float = world.play_time
	_expect(root.get_node("QuestDB").story_line("inicio_eixo") == "star", "a história principal começa pela carroça")
	await _follow("inicio_eixo")
	await _take("inicio_ratos", "lenhafria_carreteira")
	await _follow("inicio_ratos")
	if _full():
		await _die_in_village()
	await _take("inicio_folego", "lenhafria_moradora")
	if _full():
		await _save_and_load("inicio_folego")
	await _follow("inicio_folego")
	await _take("inicio_trocas", "lenhafria_mercador")
	await _follow("inicio_trocas")
	_expect(not log_.is_available("inicio_montaria"), "Nico só pede o favor depois da carta")
	await _take("inicio_carta", "lenhafria_carreteira")
	_expect(not fog.is_revealed("overworld", Vector2i(-63, 81)), "a estrada ainda não está no mapa")
	var level: int = player.stats.level
	await _follow("inicio_carta")
	var mounts := root.get_node("Mounts")
	_expect(log_.get_status("inicio_montaria") == 3 and mounts.active == "cavalo_soneca", "o favor de Nico dá o Soneca")
	_expect(is_equal_approx(mounts.speed("cavalo_soneca"), 0.3), "Soneca: 30% mais rápido")
	_expect(grid.cell_of(player).length() < 40.0, "a última entrega é no Bastião (%s)" % grid.cell_of(player))
	_expect(fog.is_revealed("overworld", CITY), "Bastião descoberto")
	_expect(log_.get_status("rat_problem") == 0 and log_.is_available("rat_problem"), "missões da cidade continuam à espera")
	_expect(player.stats.level <= 4, "nível de chegada %d" % player.stats.level)
	_expect(deaths == 0, "sobreviveu às missões e à estrada (%d mortes)" % deaths)
	print("%s: saiu nível %d, chegou nível %d, %d ouro, menor vida %d%%, %d poções, %.1f min de jogo" % [_who(), level, player.stats.level, player.inventory.gold,
		roundi(lowest * 100), potions, (world.play_time - began) / 60.0])
	await _shot("9_chegada")
	# Quem já fez, ou não tem como fazer, não fica preso na etapa.
	_expect(log_._already({"event": "equip", "detail": "helmet"}) and log_._already({"event": "learn"}), "gorro e talento já contam")
	_expect(not log_._already({"event": "cast"}), "com habilidade na barra, é preciso usá-la")
	for i in 5:
		player.spell_caster.set_slot(i, "")
	_expect(log_._already({"event": "cast"}), "barra vazia não prende a missão")
	var left: int = player.inventory.quick_count(0)
	if left == 0:
		player.inventory.add_item("small_health_potion", 1)
	_expect(not log_._already({"event": "potion"}), "com poção na mochila, é preciso beber")
	while player.inventory.quick_count(0) > 0:
		player.inventory.remove_item(player.inventory.quick_item(0), 1)
	_expect(log_._already({"event": "potion"}), "sem poção de vida, a etapa não prende")
	Engine.time_scale = 1.0
	print("%s: %d ok, %d falha(s)" % [String(get_script().resource_path).get_file().get_basename(), ok, failures])
	quit(1 if failures else 0)

## Só uma das variantes confere morte e save; as outras jogam direto.
func _full() -> bool:
	return get_script().resource_path.ends_with("/check_opening.gd")

# ------------------------------------------------------------------- começo

func _start() -> void:
	change_scene_to_file("res://scenes/ui/start_menu.tscn")
	await _wait_frames()
	await _click("Novo jogo")
	_bind()
	_expect(grid.cell_of(player) == START, "nasce em Lenhafria (%s)" % grid.cell_of(player))
	_expect(not log_.get_active_ids().has("inicio_eixo"), "missão só depois da criação")
	var intro := current_scene.get_node_or_null("Prologue")
	_expect(intro != null and paused, "prólogo antes da criação")
	var timeout := int(intro.get_script().LENGTH * 60) + 120 if intro else 0
	for i in timeout:
		if not is_instance_valid(intro):
			break
		await process_frame
	_expect(not is_instance_valid(intro), "prólogo termina sem precisar pular")
	_expect(paused and current_scene.has_node("ClassSelect"), "criação depois do prólogo")
	current_scene.get_node("ClassSelect")._on_chosen(_who())
	for i in 200:
		if panel.visible:
			break
		await process_frame
	_expect(player.stats.level == 1, "nível 1")
	_expect(panel.visible and paused, "bilhete de abertura")
	_expect(not panel.lines_label.text.contains("{") and panel.lines_label.text.contains("W"), "teclas no bilhete (%s)" % panel.lines_label.text)
	await _shot("1_abertura")
	await _press("Continuar.")
	_expect(not paused, "fechar o bilhete solta o jogo")
	await create_timer(0.5).timeout
	_expect(fog.is_revealed("overworld", VILLAGE) and not fog.is_revealed("overworld", CITY), "mapa aberto no vilarejo e fechado no Bastião")
	_expect(log_.get_active_ids() == ["inicio_eixo"], "primeira missão ativa")
	var mark: Dictionary = load("res://scenes/ui/quest_target.gd").find_target(self, "inicio_eixo", player.global_position)
	_expect(mark.get("kind") == "npc" and mark.node.npc_id == "lenhafria_carreteira", "marcador na carreteira")
	_expect(log_.describe_progress("inicio_eixo").contains("E"), "tecla no objetivo (%s)" % log_.describe_progress("inicio_eixo"))
	var spot := "res://scripts/world/respawn.gd"
	_expect(load(spot).nearest("overworld", Vector2i(-63, 81)).id == "lenhafria", "quem não viu o Bastião volta ao vilarejo")
	await create_timer(1.0).timeout
	await _shot("2_vilarejo")
	Engine.time_scale = SPEED

func _die_in_village() -> void:
	var state: Dictionary = log_.serialize()
	player.stats.take_damage(99999, null)
	await _wait_frames(10)
	var screen := get_first_node_in_group("death_screen")
	_expect(screen.is_open() and screen.button.text.contains("Lenhafria"), "tela de morte: %s" % screen.button.text)
	screen.revive()
	await _wait_frames()
	_expect(grid.cell_distance(grid.cell_of(player), VILLAGE) < 20, "renasce no vilarejo (%s)" % grid.cell_of(player))
	_expect(log_.serialize() == state, "a morte não mexe nas missões")

func _save_and_load(id: String) -> void:
	await _event_step(log_.objective(id))
	var step: int = log_.step_index(id)
	var at: Vector2i = grid.cell_of(player)
	Engine.time_scale = 1.0
	_expect(saves.save_game(1), "salvou no meio da missão")
	await _key(KEY_ESCAPE)
	await _click("Menu inicial")
	await _click("Voltar ao início")
	await _click("Carregar")
	await _click("Slot1")
	await _wait_frames(20)
	_bind()
	_expect(grid.cell_distance(grid.cell_of(player), at) <= 1, "volta onde salvou (%s, era %s)" % [grid.cell_of(player), at])
	_expect(not panel.visible, "sem bilhete de abertura ao carregar")
	_expect(log_.step_index(id) == step and log_.get_status(id) == 1, "etapa preservada")
	_expect(log_.get_status("inicio_ratos") == 3, "missões entregues preservadas")
	_expect(not fog.is_revealed("overworld", CITY), "névoa preservada")
	_expect(load("res://scripts/world/respawn.gd").nearest("overworld", at).id == "lenhafria", "renascer preservado")
	Engine.time_scale = SPEED

# ------------------------------------------------------------------ jogador

func _act(action: String) -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		root.push_input(ev)
		await process_frame

func _hold(dir: Vector2i) -> void:
	for a: String in DIRS:
		var want: bool = (DIRS[a].x != 0 and DIRS[a].x == signi(dir.x)) or (DIRS[a].y != 0 and DIRS[a].y == signi(dir.y))
		if want != Input.is_action_pressed(a):
			if want:
				Input.action_press(a)
			else:
				Input.action_release(a)

func _stop() -> void:
	_hold(Vector2i.ZERO)
	Input.action_release("attack")

func _press(part: String) -> bool:
	for b: Button in panel.choices_box.get_children():
		if not b.disabled and b.text.contains(part):
			b.pressed.emit()
			await _wait_frames(3)
			return true
	return false

func _labels() -> Array:
	return panel.choices_box.get_children().map(func(b: Button) -> String: return b.text)

func _threat() -> Node2D:
	var best: Node2D = null
	var near := 4
	for e: Node2D in get_nodes_in_group("enemy"):
		if e._dying or e.neutral:
			continue
		var d: int = grid.cell_distance(grid.cell_of(e), grid.cell_of(player))
		if d < near:
			near = d
			best = e
	return best

func _care() -> void:
	var life: float = float(player.stats.hp) / player.stats.max_hp
	lowest = minf(lowest, life)
	if life < 0.4 and player.inventory.quick_cooldown() <= 0.0 and player.inventory.quick_count(0) > 0:
		potions += 1
		await _act("potion_1")
	var screen := get_first_node_in_group("death_screen")
	if screen.is_open():
		deaths += 1
		screen.revive()
		await _wait_frames()

## Anda até `reach` células de `to`, lutando com quem atacar no caminho.
func _walk(to: Vector2i, reach := 1, fight := true) -> bool:
	# Viagem longa: pela estrada que Nico risca no mapa, não pelo mato.
	if grid.cell_distance(grid.cell_of(player), to) > 70:
		for step: Dictionary in root.get_node("QuestDB").get_quest("inicio_carta").steps:
			for c: Array in step.get("reveal", []):
				if not await _walk(Vector2i(int(c[0]), int(c[1])), 3, fight):
					return false
	var t := 0.0
	var path: Array = []
	var last := Vector2i(99999, 0)
	var still := 0
	while t < 200.0:
		var at: Vector2i = grid.cell_of(player)
		if grid.cell_distance(at, to) <= reach:
			_stop()
			return true
		await _care()
		if fight and _threat():
			await _fight(_threat())
			path = []
			continue
		still = still + 1 if at == last else 0
		last = at
		if path.is_empty() or still > 20 or not at in path:
			path = _path(at, grid.nearest_free(to, player), still <= 20)
			still = 0
			if path.size() < 2:
				break
		var i: int = path.find(at)
		_hold(path[mini(i + 1, path.size() - 1)] - at)
		await physics_frame
		t += root.get_physics_process_delta_time()
	_stop()
	return false

## Caminho com a célula de partida na frente.
func _path(from: Vector2i, to: Vector2i, through: bool) -> Array:
	var p: Array = grid.find_path(from, to, player, through)
	return p if not p.is_empty() and p[0] == from else [from] + p

func _fight(mob: Node2D) -> void:
	var t := 0.0
	var ranged: bool = not player.spell_caster.primary_is_melee()
	while is_instance_valid(mob) and not mob._dying and t < 60.0:
		await _care()
		if player.get_locked_target() != mob:
			await _act("target_lock")
		var a: Vector2i = grid.cell_of(player)
		var b: Vector2i = grid.cell_of(mob)
		var far: int = grid.cell_distance(a, b)
		if far > (4 if ranged else 1):
			var path := _path(a, b, true)
			_hold(path[1] - a if path.size() > 1 else Vector2i.ZERO)
			Input.action_release("attack")
		else:
			_hold(Vector2i.ZERO)
			Input.action_press("attack")
		await physics_frame
		t += root.get_physics_process_delta_time()
	_stop()

func _npc(id: String) -> Node2D:
	for n: Node2D in get_nodes_in_group("npc"):
		if n.npc_id == id:
			return n
	return null

func _talk(id: String) -> bool:
	if panel.visible:
		panel._close()
	var npc := _npc(id)
	if not _expect(await _walk(grid.cell_of(npc)), "caminho até %s (%s)" % [id, grid.cell_of(player)]):
		return false
	await create_timer(0.3).timeout
	await _act("interact")
	await _wait_frames(3)
	if not panel.visible or panel._current_npc != npc:
		# Outro interagível mais perto: fala direto com quem se quer.
		panel._close()
		npc.interact(player)
		await _wait_frames(3)
	return _expect(panel.visible, "%s conversa" % id)

func _take(id: String, giver: String) -> void:
	await _talk(giver)
	_expect(await _press("Missão: " + root.get_node("QuestDB").get_quest(id).name), "%s: oferta (%s)" % [id, _labels()])
	await _shot("3_oferta_" + id)
	_expect(await _press("Aceito."), "%s: aceite" % id)
	if panel.visible and not id in ["inicio_carta"]:
		panel._close()
		await process_frame

## Cumpre as etapas uma a uma, como o objetivo manda, e recebe a recompensa.
func _follow(id: String) -> void:
	var guard := 0
	while log_.get_status(id) == 1 and guard < 12:
		guard += 1
		var step: Dictionary = log_.objective(id)
		var index: int = log_.step_index(id)
		_expect(not log_.describe_progress(id).contains("{"), "%s: teclas no texto" % id)
		await _shot("%s_%d" % [id, index + 1])
		match String(step.type):
			"talk", "deliver":
				if not panel.visible:
					await _talk(step.target)
				await _press(String(step.get("ask", "")))
				_expect(await _press("Entregar " if step.type == "deliver" else String(step.reply)), "%s: resposta %d (%s)" % [id, index + 1, _labels()])
			"use":
				for i: int in step.points.size():
					if i in log_.used_points(id):
						continue
					var c := Vector2i(int(step.points[i].cell[0]), int(step.points[i].cell[1]))
					_expect(await _walk(c), "caminho até o ponto %s" % c)
					# Com uma criatura em cima, o ponto nasce na célula ao lado.
					for q: Node2D in get_nodes_in_group("interactable"):
						if q.get("anchor_cell") != null and q.index == i and grid.cell_distance(grid.world_to_cell(q.global_position), c) <= 3:
							await _walk(grid.world_to_cell(q.global_position))
					await create_timer(0.3).timeout
					await _act("interact")
					await _wait_frames(4)
					# O ponto pode abrir um bilhete, que pausa o jogo até ser lido.
					if panel.visible:
						await _shot("bilhete_%s_%d" % [id, i])
						panel._close()
						await _wait_frames(2)
			"kill":
				for i in 12:
					if log_.step_index(id) != index or log_.get_status(id) != 1:
						break
					await _hunt(step.target)
			"event":
				await _event_step(step)
		if not _expect(log_.get_status(id) != 1 or log_.step_index(id) != index, "%s etapa %d não avançou" % [id, index + 1]):
			return
	if not _labels().any(func(l: String) -> bool: return l.contains("Receber")) or not panel.visible:
		await _talk(log_.ender(id))
		_expect(await _press("Concluir: "), "%s: entrega (%s)" % [id, _labels()])
	_expect(await _press("Receber"), "%s: recompensa" % id)
	_expect(log_.get_status(id) == 3, "%s concluída" % id)
	if id == "inicio_carta":
		var next: String = "Missão: " + root.get_node("QuestDB").get_quest("three_mute_runes").name
		_expect(panel.visible and _labels().any(func(l: String) -> bool: return l.ends_with(next)), "o mestre recebe a carta e já oferece as runas (%s)" % [_labels()])
		await _shot("runas")
	if panel.visible:
		panel._close()
	await _wait_frames(2)

## Vai ao mato marcado no mapa e luta com o bicho mais perto.
func _hunt(mob: String) -> void:
	var mark: Dictionary = load("res://scenes/ui/quest_target.gd").find_target(self, log_.get_active_id(), player.global_position)
	if not _expect(not mark.is_empty(), "marcador da caçada (%s, %s em %s, etapa %d)" % [mob, log_.get_active_id(), grid.cell_of(player), log_.step_index(log_.get_active_id())]):
		return
	var prey := _prey(mob)
	if prey == null:
		await _walk(grid.world_to_cell(mark.pos), 6)
		prey = _prey(mob)
	if prey == null:
		var sp: Node2D = mark.node if mark.get("node") else null
		if sp:
			await _walk(grid.cell_of(sp), 3)
		prey = _prey(mob)
	if prey:
		await _walk(grid.cell_of(prey), 5, false)
		if is_instance_valid(prey):
			await _fight(prey)

func _prey(mob: String) -> Node2D:
	var best: Node2D = null
	for e: Node2D in get_nodes_in_group("enemy"):
		if e.enemy_id == mob and not e._dying and grid.cell_distance(grid.cell_of(e), grid.cell_of(player)) < 16:
			if best == null or player.global_position.distance_to(e.global_position) < player.global_position.distance_to(best.global_position):
				best = e
	return best

func _event_step(step: Dictionary) -> void:
	match String(step.event):
		"quest":
			# A conversa com quem espera o favor já cai na oferta.
			_expect(panel.visible and await _press("Aceito."), "%s: oferta na mesma conversa (%s)" % [step.detail, _labels()])
			if panel.visible:
				panel._close()
				await process_frame
			await _follow(step.detail)
		"equip":
			var inv: Node = player.inventory
			await _act("toggle_inventory")
			_expect(paused, "a bolsa abre")
			for i: int in inv.slots.size():
				if inv.slots[i].get("item_id", "") == "leather_cap":
					inv.use_item(i)
					break
			await _wait_frames(3)
			await _shot("bolsa")
			await _act("toggle_inventory")
		"lock":
			await _walk(grid.world_to_cell(load("res://scenes/ui/quest_target.gd").find_target(self, "inicio_ratos", player.global_position).pos), 4, false)
			for i in 20:
				var prey := _prey("rat")
				if prey:
					await _walk(grid.cell_of(prey), 5, false)
				await _act("target_lock")
				if player.get_locked_target():
					break
				await create_timer(1.0).timeout
			await _shot("mira")
		"loot":
			for i in 5:
				var body := _corpse()
				if body == null:
					await _hunt("rat")
					continue
				await _walk(grid.cell_of(body))
				await create_timer(0.3).timeout
				await _act("interact")
				await _wait_frames(4)
				var loot := current_scene.get_node("LootPanel")
				if loot.visible:
					await _shot("saque")
					loot.take_all_button.pressed.emit()
					await _wait_frames(3)
					if loot.visible:
						loot.close()
					break
		"potion":
			# Pode ter acabado de beber uma em combate.
			while player.inventory.quick_cooldown() > 0.0:
				await physics_frame
			await _act("potion_1")
		"cast":
			await _cast()
		"learn":
			for i in 30:
				if root.get_node("PerkSystem").points > 0:
					break
				await _hunt("rat")
			await _act("toggle_perks")
			_expect(paused, "os talentos abrem")
			await _shot("talentos")
			var open: Array = root.get_node("PerkSystem").available_perks()
			if _expect(not open.is_empty(), "há talento para comprar no nível %d" % player.stats.level):
				root.get_node("PerkSystem").buy(open[0])
			await _act("toggle_perks")
		"sell", "buy":
			await _talk(step.target)
			await _press("mercadorias")
			await _wait_frames(4)
			var shop := current_scene.get_node("ShopPanel")
			if _expect(shop.visible, "a loja abre"):
				await _shot("loja_" + step.event)
				if step.event == "sell":
					_expect(player.inventory.has_item("rat_tail"), "caudas para vender")
					shop._on_sell_pressed("rat_tail", 1)
				else:
					shop._on_buy_pressed("small_health_potion", 20)
				await _wait_frames(3)
				await _act("ui_cancel")
				if shop.visible:
					shop._close()
		"map":
			_expect(fog.is_revealed("overworld", Vector2i(-63, 81)) and not fog.is_revealed("overworld", CITY), "Nico riscou a estrada, o Bastião segue por descobrir")
			_expect(load("res://scripts/world/respawn.gd").nearest("overworld", Vector2i(-31, 55)).id == "lenhafria", "quem cai na estrada volta ao vilarejo")
			await _act("world_map")
			await _wait_frames(6)
			_expect(paused, "o mapa abre")
			await _shot("mapa")
			await _act("world_map")
	await _wait_frames(3)
	if paused:
		print("AVISO: pausado depois de ", step.event)

func _corpse() -> Node2D:
	var best: Node2D = null
	for c: Node2D in get_nodes_in_group("corpse"):
		if best == null or player.global_position.distance_to(c.global_position) < player.global_position.distance_to(best.global_position):
			best = c
	return best

## Qualquer habilidade da barra que aceite ser usada agora.
func _cast() -> void:
	for i in 5:
		if player.spell_caster.get_spell_id(i).is_empty():
			continue
		await _act("cast_%d" % (i + 1))
		await create_timer(0.5).timeout
		if log_.objective("inicio_folego").get("event") != "cast":
			return
