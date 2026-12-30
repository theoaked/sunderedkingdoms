extends "res://tools/check_menu_v8.gd"
## Checagem das montarias:
##  - catálogo, arte e preços; toda montaria tem de onde vir;
##  - comprar, equipar, painel do haras com teclado e controle;
##  - montar/desmontar (F e direcional para cima), velocidade, combate travado,
##    golpe desmonta, transformação desfeita, masmorra e casas recusam;
##  - recompensa de missão, save, partida antiga;
##  - o cavaleiro mostra o equipamento atual e a montaria certa.
## Com janela e `-- --shots=<pasta>` salva o cavaleiro em todas as direções.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_mounts.gd -- --save-path=<tmp>/

const BIOMES := ["plains", "forest", "desert", "snow"]

var M: Node
var TransmutationS: Script

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_mounts: use -- --save-path=<pasta temporária>/")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	UIPauseS = load("res://scenes/ui/ui_pause.gd")
	M = _g("Mounts")
	TransmutationS = load("res://scripts/abilities/transmutation.gd")
	_check_catalog()
	await _new_game("knight")
	_open_place()
	_check_owning()
	await _check_riding()
	await _check_combat()
	await _check_places()
	await _check_panel()
	await _check_visit()
	await _check_quests_and_save()
	if not _shots.is_empty():
		await _take_shots()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_mounts: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _riding() -> Node:
	return _player().get_node("Riding")

func _visual() -> Node:
	return _player().get_node("Visual")

func _go(cell: Vector2i) -> void:
	_player().global_position = _g("Grid").cell_to_world(cell)
	_player().grid_sync()

## Rua livre, longe de portas e casas.
func _open_place() -> void:
	var grid := _g("Grid")
	var p := _player()
	var at: Vector2i = p.get_cell()
	for r in range(0, 40):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var cell := at + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != r or _riding().indoors(cell):
					continue
				var free := true
				for i in range(-3, 4):
					free = free and grid.is_walkable(cell + Vector2i(i, 0)) and grid.is_walkable(cell + Vector2i(0, i))
				if free:
					_go(cell)
					return

func _check_catalog() -> void:
	print("=== catálogo")
	var quest_db := _g("QuestDB")
	var cat: Dictionary = M.catalog()
	_check(cat.size() >= 20, "%d montarias" % cat.size())
	var seen: Dictionary = {}
	for id: String in cat:
		var m: Dictionary = cat[id]
		_check(not M.species(id).is_empty() and not String(m.desc).is_empty(), "%s: espécie e descrição" % id)
		_check(not seen.has(m.name), "%s: nome único" % id)
		seen[m.name] = true
		_check(m.speed >= .3 and m.speed <= 1.0, "%s: velocidade %s" % [id, m.speed])
		_check(m.has("quest") != m.has("price"), "%s: vem de missão ou de haras" % id)
		if m.has("quest"):
			_check(not quest_db.get_quest(m.quest).is_empty(), "%s: missão %s existe" % [id, m.quest])
			_check(M.quest_mount(m.quest) == id and quest_db.reward(m.quest).get("mount") == id, "%s: recompensa ligada" % id)
			_check(m.name in quest_db.reward_text(m.quest), "%s: recompensa no diário" % id)
			_check(m.gift in quest_db.get_quest(m.quest).done, "%s: fala de entrega" % id)
		else:
			_check(m.price > 0 and not m.biomes.is_empty(), "%s: preço e bioma" % id)
		var art: Dictionary = M.art(id)
		var tex: Texture2D = M.texture(id)
		_check(tex and tex.get_width() == art.cell * art.columns and tex.get_height() == art.cell * 8, "%s: folha completa" % id)
		_check(M.icon(id) != null and art.seats.size() == 8 and art.seats[0].size() == 9, "%s: ícone e selas" % id)
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		_check_cycle(id, img)
		for i in 72:
			var c: int = art.cell
			var used := img.get_region(Rect2i(i % 9 * c, i / 9 * c, c, c)).get_used_rect()
			_check(used.size.x > 10 and used.position.x > 0 and used.position.y > 0 and used.end.x < c and used.end.y < c, "%s: quadro %d inteiro" % [id, i])
	var by_species: Dictionary = {}
	for id: String in cat:
		by_species.get_or_add(cat[id].species, {})[cat[id].speed] = true
	for sp in by_species:
		_check(by_species[sp].size() >= 2, "%s: mais de uma velocidade" % sp)
	for b in BIOMES:
		var stock: Array = M.stock(b)
		_check(stock.size() >= 4, "%s vende %d" % [b, stock.size()])
		for i in range(1, stock.size()):
			_check(M.price(stock[i - 1]) <= M.price(stock[i]), "%s: ordem de preço" % b)
	_check(not "lobo_neve" in M.stock("desert") and not "camelo_areia" in M.stock("snow"), "bioma respeitado")
	_check(InputMap.has_action("mount"), "ação mount")
	# A tecla e o botão não disputam com outra ação do jogo.
	for action in InputMap.get_actions():
		if String(action) == "mount" or String(action).begins_with("ui_"):
			continue
		for ev in InputMap.action_get_events(action):
			for mine in InputMap.action_get_events("mount"):
				_check(not ev.is_match(mine), "atalho livre (%s)" % action)

func _check_cycle(id: String, img: Image) -> void:
	var animal: Node = load("res://scripts/visual/mount_sprite.gd").new()
	animal.setup(id)
	var species: Dictionary = M.species(id)
	var trot := String(M.info(id).species) in ["bear", "stag", "wolf"]
	var reference := []
	for row in 4:
		var cells := {}
		var heights := []
		for frame in range(1, 9):
			animal.pose(row, frame, true)
			var cell: Vector2i = animal._cell
			cells[-cell.x if animal._mirrored else cell.x] = true
			if M.info(id).species == "stag" and row == 2:
				_check_stag_hooves(animal, img)
			var lateral := row == 1 or row == 3
			_check(cell.y == (row if trot and lateral else row + 4), "%s: faixa de corrida %d" % [id,row])
			heights.append(animal.seat().y)
		_check(cells.size() == 8 and not cells.has(0), "%s: ciclo inteiro %d" % [id,row])
		if trot:
			var low: float = heights.max()
			var lift := heights.map(func(y): return low - y)
			if row == 0:
				reference = lift
			_check(lift == reference and lift.slice(0,4) == lift.slice(4) and lift.max() > 0, "%s: dois apoios alinhados %d" % [id,row])
			for beat in species.contacts[0]:
				_check(lift[int(beat)-1] == 0, "%s: sela no apoio %d" % [id,beat])
		animal.pose(row, 0, false)
		_check(animal._cell == Vector2i(0,row) and animal._offset == Vector2.ZERO, "%s: repouso %d" % [id,row])
	animal.free()

func _check_stag_hooves(animal: Node, img: Image) -> void:
	# Mede o último pixel de cada casco na faixa central, já na altura
	# em que o animal aparece em cena. Os apoios devem alternar.
	var c := int(animal.art.cell)
	var origin: Vector2i = animal._cell * c
	var soles := []
	for x in [c / 2 - 8, c / 2]:
		var strip := img.get_region(Rect2i(origin + Vector2i(x, 0), Vector2i(8, c)))
		soles.append(strip.get_used_rect().end.y + animal._offset.y)
	if animal._mirrored:
		soles.reverse()
	var at := "%s sul, quadro %d" % [animal.mount_id, animal.frame]
	var ground := int(animal.art.ground) + 4
	if animal.frame in [1, 5]:
		var lead := 0 if animal.frame == 1 else 1
		_check(soles[lead] == ground and soles[1-lead] < ground, at + ": casco de apoio")
	else:
		_check(soles.max() < ground, at + ": fora do apoio")

func _check_owning() -> void:
	print("=== compra")
	var inv := _player().get_node("Inventory")
	_check(M.owned.is_empty() and M.active.is_empty(), "jogo novo sem montaria")
	_check(not _riding().call_mount() and not _riding().is_mounted(), "sem montaria não monta")
	inv.gold = 100
	_check(not M.buy("cavalo_castanho", inv) and inv.gold == 100, "sem ouro não compra")
	inv.gold = 5000
	_check(M.buy("cavalo_castanho", inv) and inv.gold == 5000 - M.price("cavalo_castanho"), "compra desconta o ouro")
	_check(M.active == "cavalo_castanho", "a primeira já vem equipada")
	_check(not M.buy("cavalo_castanho", inv), "não compra duas vezes")
	_check(not M.buy("corcel_estrela", inv), "a de missão não se compra")
	_check(M.buy("camelo_areia", inv) and M.active == "cavalo_castanho", "a segunda não troca sozinha")
	_check(not M.equip("urso_branco") and M.equip("camelo_areia") and M.equip("cavalo_castanho"), "só equipa o que tem")

func _check_riding() -> void:
	print("=== montar")
	var p := _player()
	var foot: float = p.get_move_speed()
	var top: float = _visual().visual_top()
	await _key(KEY_F)
	_check(_riding().is_mounted(), "F monta")
	_check(is_equal_approx(p.get_move_speed(), foot * 1.4), "velocidade %.1f → %.1f" % [foot, p.get_move_speed()])
	_check(_visual().get_node_or_null("Ride") != null and not _visual()._rig.visible, "cavaleiro no lugar do boneco")
	_check(_visual().visual_top() < top - 3.0, "topo sobe com a sela (%.1f → %.1f)" % [top, _visual().visual_top()])
	await _key(KEY_F)
	_check(not _riding().is_mounted() and _visual()._rig.visible, "F desmonta")
	_check(is_equal_approx(p.get_move_speed(), foot), "velocidade volta")
	await _pad(JOY_BUTTON_DPAD_UP)
	_check(_riding().is_mounted(), "direcional para cima monta")
	# Anda de verdade e compara a distância.
	var spans: Array = []
	for mounted in [false, true]:
		if _riding().is_mounted() != mounted:
			_riding().toggle()
		var from := p.global_position
		Input.action_press("move_right")
		for i in 24:
			await physics_frame
		spans.append(p.global_position.distance_to(from))
		if mounted:
			var ride: Node = _visual().get_node("Ride")
			_check(ride._row == 3 and ride._frame > 0, "galopa para a direita")
			_check(ride._below.row == 3 and ride._below.gallop and ride._below.frame == ride._frame, "animal no mesmo quadro")
		Input.action_release("move_right")
		for i in 20:
			await physics_frame
		_go(p.get_cell() - Vector2i(roundi(spans[-1] / 32.0), 0))
	_check(spans[1] > spans[0] * 1.2, "anda mais longe montado (%.0f → %.0f px)" % spans)
	_check(_visual().get_node("Ride")._frame == 0, "parado fica na pose parada")
	# Trocar de equipamento montado atualiza o cavaleiro.
	var before: int = _visual().get_node("Ride")._torso.get_child_count()
	p.get_node("Inventory").add_item("iron_helmet", 1)
	_check(before >= 2, "cavaleiro com %d camadas" % before)
	for l: Dictionary in _visual()._layers:
		if l.has("held"):
			_check(before < _visual()._layers.size(), "armas guardadas")
	M.equip("camelo_areia")
	_check(not _riding().is_mounted(), "trocar de montaria desmonta")
	M.equip("cavalo_castanho")

func _check_combat() -> void:
	print("=== combate")
	var p := _player()
	var caster := p.get_node("SpellCaster")
	var stats := p.get_node("Stats")
	stats.mana = stats.max_mana
	_riding().call_mount()
	var slot := -1
	for i in caster.loadout.size():
		if not String(caster.loadout[i]).is_empty():
			slot = i
			break
	_check(slot >= 0, "há magia na barra")
	_check(not caster.cast(slot) and caster.get_cooldown(slot) <= 0.0, "magia recusada montado")
	_check(not caster.cast_primary(), "ataque padrão recusado (magia)")
	p._primary_attack()
	_check(_visual()._action == "", "sem golpe montado")
	_check(not p.start_dash(3, 12.0, true), "sem rolamento montado")
	_check(_riding().is_mounted(), "tentar atacar não desmonta")
	stats.take_damage(3, null)
	_check(not _riding().is_mounted(), "um golpe desmonta na hora")
	_check(not _riding().call_mount(), "animal assustado não volta logo")
	_check(_riding().calm_left() > 2.0, "espera de %.1f s" % _riding().calm_left())
	_riding()._process(3.1)
	_check(_riding().call_mount(), "volta depois de se acalmar")
	stats.invulnerable = true
	stats.take_damage(3, null)
	_check(_riding().is_mounted(), "dano anulado não desmonta")
	stats.invulnerable = false
	_riding().dismount()
	# Transformação.
	var spell: Dictionary = {}
	for id in _g("SpellDB").all_ids():
		var s: Dictionary = _g("SpellDB").get_spell(id)
		if String(s.get("script", "")).ends_with("transmutation.gd") and s.form.get("mob", "") != "target":
			spell = s
			break
	_check(not spell.is_empty(), "achou uma transformação")
	TransmutationS.cast(p, spell, stats, Vector2.DOWN, p.global_position)
	await _wait(2)
	_check(TransmutationS.active_on(p) != null, "transformado")
	_check(_riding().call_mount(), "monta transformado")
	await _wait(2)
	_check(TransmutationS.active_on(p) == null, "montar desfaz a transformação")
	_check(_visual().get_node_or_null("Ride") != null and not _visual()._morph_active, "aparência volta ao normal")
	_riding().dismount()
	await _wait(2)
	_check(_visual()._rig.visible, "boneco a pé visível")
	# Morte.
	_riding().call_mount()
	stats.hp = 1
	stats.take_damage(9999, null)
	_check(not _riding().is_mounted(), "morrer desmonta")
	await _wait(3)
	stats.restore_full()
	stats.is_dead = false
	paused = false
	for c in _main.get_children():
		if c.is_in_group("death_screen"):
			c.hide()
			UIPauseS.release(c)
	_main.queue_free()
	await _wait(3)
	M.reset()
	await _new_game("mage")
	_open_place()
	M.grant("lobo_neve")
	_riding().call_mount()
	caster = _player().get_node("SpellCaster")
	_check(not caster.cast_primary() and not caster.cast(0), "mago também não conjura montado")
	_riding().dismount()

func _check_places() -> void:
	print("=== lugares")
	var p := _player()
	var relief := get_first_node_in_group("overworld_relief")
	var origin: Vector2i = relief._houses.keys()[0]
	var inside := origin + Vector2i(2, 2)
	_check(_riding().indoors(inside), "dentro de casa é interior")
	_check(not _riding().indoors(p.get_cell()), "rua não é interior")
	var stable_seen := false
	for lot: Dictionary in relief._lots:
		var cell: Vector2i = lot.rect.position + lot.rect.size / 2
		if lot.kind == "stable":
			stable_seen = true
			_check(not _riding().indoors(cell), "cocheira permite montar")
		else:
			_check(_riding().indoors(cell), "%s é interior" % lot.kind)
	_check(stable_seen, "há haras no mapa")
	var street: Vector2i = p.get_cell()
	_riding().call_mount()
	_go(inside)
	p.stepped.emit(inside)
	_check(not _riding().is_mounted(), "entrar em casa desmonta")
	_check(not _riding().call_mount(), "dentro de casa não monta")
	_go(street)
	_riding().call_mount()
	_g("WorldManager").load_map_now("crypt")
	await _wait(4)
	_check(not _riding().is_mounted(), "masmorra desmonta")
	_check(not _riding().call_mount(), "masmorra não aceita montaria")
	_g("WorldManager").load_map_now("overworld")
	await _wait(4)
	_open_place()
	_check(_riding().call_mount(), "de volta ao mundo, monta")
	_riding().dismount()

func _check_panel() -> void:
	print("=== haras")
	var panel := get_first_node_in_group("stable_panel")
	var inv := _player().get_node("Inventory")
	inv.gold = 9000
	for sid in ["bastiao", "altarrubra", "porto_bruma", "solmorto", "fortefrio", "musgo", "lenhafria", "moinho", "vau_sereno", "oasis", "escorpiao", "pinhal", "lareira"]:
		_check(M.stable_biome(sid) in BIOMES, "%s: bioma do haras" % sid)
	_g("EventBus").stable_requested.emit("fortefrio")
	await _wait(3)
	_check(panel.visible and paused, "painel abre e pausa")
	_check(panel._list.get_node_or_null("Row_lobo_neve") != null, "mostra a montaria que já tem")
	_check(panel._list.get_node_or_null("Row_urso_pardo") != null and panel._list.get_node_or_null("Row_camelo_areia") == null, "vende só as do bioma")
	var focus := root.gui_get_focus_owner()
	_check(focus is Button and panel.is_ancestor_of(focus), "foco inicial no painel")
	_check(panel._doll._ride != null and panel._doll._ride.mount_id == "lobo_neve", "prévia com o personagem montado")
	if not _shots.is_empty():
		await _shot("painel_haras.png")
	# Com o controle: desce até a primeira à venda e confirma.
	var goal: Button = panel._list.get_node("Row_urso_pardo/Action")
	for i in 12:
		if root.gui_get_focus_owner() == goal:
			break
		await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(root.gui_get_focus_owner() == goal and panel._shown == "urso_pardo", "controle alcança e mostra a prévia")
	await _pad(JOY_BUTTON_A)
	await _wait(2)
	_check(M.owns("urso_pardo") and M.active == "urso_pardo" and inv.gold == 3000, "compra pelo controle e já equipa")
	_check(panel.visible and root.gui_get_focus_owner() != null, "continua aberto com foco")
	panel._buy("urso_branco")
	_check(not M.owns("urso_branco") and inv.gold == 3000, "sem ouro não leva")
	await _key(KEY_ESCAPE)
	_check(not panel.visible and not paused, "Esc fecha e despausa")
	# Outro haras, outro bioma: as compradas aparecem todas.
	_g("EventBus").stable_requested.emit("solmorto")
	await _wait(3)
	_check(panel._list.get_node_or_null("Row_urso_pardo") != null and panel._list.get_node_or_null("Row_lobo_neve") != null, "compradas em qualquer haras")
	panel._equip("lobo_neve")
	_check(M.active == "lobo_neve", "equipa longe de onde comprou")
	await _pad(JOY_BUTTON_B)
	_check(not panel.visible, "B fecha")
	var bar := _main.find_child("SpellBar", true, false)
	_check(bar and bar.find_child("MountSlot", true, false) != null, "montaria na barra do HUD")
	# Tratador de cada haras.
	var keeper: Script = load("res://scripts/npcs/stable_keeper.gd")
	var keepers := get_nodes_in_group("npc").filter(func(n: Node) -> bool: return String(n.npc_id).begins_with("stable_"))
	_check(keepers.size() == 13, "%d tratadores" % keepers.size())
	for n in keepers:
		var page: Dictionary = keeper.page(n)
		_check(page.lines.size() >= 2 and page.choices[0].arg == "open", "%s: página" % n.npc_id)
		_check(not _g("DialogueDB").get_dialogue(n.dialogue_id).get("stable_name", "").is_empty(), "%s: nome do haras" % n.npc_id)
	if not keepers.is_empty():
		_check(keeper.choose(keepers[0], "open") == false, "abrir fecha o diálogo")
		await _wait(3)
		_check(panel.visible, "o tratador abre o painel")
		panel.close()

## O caminho do jogador: fala com o tratador, abre o painel, sai montado.
func _check_visit() -> void:
	print("=== visita ao haras")
	var keeper: Node2D = null
	for n in get_nodes_in_group("npc"):
		if n.npc_id == "stable_bastiao":
			keeper = n
	_check(keeper != null, "tratador do Bastião no mapa")
	if keeper == null:
		return
	var p := _player()
	var grid := _g("Grid")
	_go(grid.world_to_cell(keeper.global_position) + Vector2i(0, 1))
	await _wait(20)
	await _key(KEY_E)
	await _wait(4)
	var dialogue := _main.find_child("DialoguePanel", true, false)
	_check(paused and dialogue != null and dialogue.visible, "E abre a conversa")
	if not _shots.is_empty():
		await _shot("conversa.png")
	var button: Button = null
	for b in dialogue.find_children("*", "Button", true, false):
		if "Ver as montarias" in (b as Button).text:
			button = b
	_check(button != null, "opção de ver as montarias")
	if button:
		button.pressed.emit()
	await _wait(4)
	var panel := get_first_node_in_group("stable_panel")
	_check(panel.visible and not dialogue.visible, "a conversa dá lugar ao painel")
	await _key(KEY_ESCAPE)
	await _wait(3)
	_check(not paused, "sair do painel devolve o jogo")
	p.get_node("Stats").invulnerable = true
	_check(_riding().call_mount(), "monta na porta do haras")
	Input.action_press("move_left")
	for i in 40:
		await physics_frame
	if not _shots.is_empty():
		await _shot("galope_oeste.png")
	Input.action_release("move_left")
	Input.action_press("move_down")
	for i in 14:
		await physics_frame
	if not _shots.is_empty():
		await _shot("galope_sul.png")
	Input.action_release("move_down")
	for i in 20:
		await physics_frame
	_check(_riding().is_mounted(), "continua montado depois do passeio")
	_riding().dismount()
	await _wait(8)
	if not _shots.is_empty():
		await _shot("desmonta.png")
	p.get_node("Stats").invulnerable = false

func _check_quests_and_save() -> void:
	print("=== missão e save")
	var log := _g("QuestLog")
	var save := _g("SaveSystem")
	_g("EventBus").quest_completed.emit("raul_stubborn_mare")
	_check(M.owns("egua_teimosa"), "missão entrega a montaria")
	M.equip("egua_teimosa")
	_riding().call_mount()
	_check(save.save_game(), "salva montado")
	var had: Array = M.owned.duplicate()
	M.reset()
	_check(not _riding().is_mounted(), "zerar desmonta")
	save.load_game()
	await _wait(4)
	_unpause()
	_check(M.owned == had and M.active == "egua_teimosa", "save guarda montarias")
	_check(not _riding().is_mounted(), "carrega desmontado")
	# Id desconhecido e ativa que não possui.
	M.deserialize({"owned": ["cavalo_baio", "nao_existe", "cavalo_baio"], "active": "nao_existe"})
	_check(M.owned == ["cavalo_baio"] and M.active == "cavalo_baio", "save estragado é corrigido")
	# Partida antiga, sem a chave, com a missão já concluída.
	M.deserialize({})
	_check(M.owned.is_empty(), "partida antiga começa sem montaria")
	log._state["sled_dogs"] = {"status": log.Status.COMPLETED, "progress": 0, "step": 0, "done": [], "choice": "", "deadline": 0, "failed": ""}
	_check(M.sync_rewards() == ["lobo_treno"] and M.active == "lobo_treno", "missão já concluída entrega a montaria")
	_check(M.sync_rewards().is_empty(), "só uma vez")

# ------------------------------------------------------------- capturas

func _take_shots() -> void:
	root.size = Vector2i(1280, 720)
	var stage := CanvasLayer.new()
	stage.layer = 90
	root.add_child(stage)
	var bg := ColorRect.new()
	bg.color = Color("6f8a55")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.add_child(bg)
	var gears := [
		{},
		{"armor": "plate_armor", "helmet": "iron_helmet"},
		{"armor": "leather_armor"},
	]
	var ids := {"cavalo": "cavalo_castanho", "camelo": "camelo_areia", "lobo": "lobo_neve", "cervo": "cervo_ruivo", "lagarto": "lagarto_ocre", "urso": "urso_branco"}
	var CV: Script = load("res://scripts/visual/character_visual.gd")
	var item_db := _g("ItemDB")
	for name: String in ids:
		var dolls: Array = []
		for r in 3:
			for c in 8:
				var holder := Node2D.new()
				holder.scale = Vector2(2.6, 2.6)
				holder.position = Vector2(80 + c * 160, 150 + r * 225)
				stage.add_child(holder)
				var d: Node2D = CV.new()
				d.auto_motion = false
				holder.add_child(d)
				d.set_appearance(_g("GameState").appearance)
				d.set_class(["knight", "mage", "archer"][r])
				var gear := {}
				for slot in gears[r]:
					if not item_db.get_item(gears[r][slot]).is_empty():
						gear[slot] = gears[r][slot]
				d.set_equipment(gear)
				d.mount(ids[name])
				var dir: Vector2 = [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT][c % 4]
				var row: int = c % 4
				d._ride.advance(0.0, row, Vector2.ZERO)
				if c >= 4:
					d._ride.advance(0.01 + r * .16, row, dir * 200.0)
				dolls.append(holder)
		await _wait(3)
		await _shot("cavaleiro_%s.png" % name)
		for h in dolls:
			h.queue_free()
		await _wait(1)
	stage.queue_free()
