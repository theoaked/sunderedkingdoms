extends "res://tools/check_save_menu.gd"
## Godot --headless --path . --script res://tools/check_options.gd -- --save-path=<pasta temporária>/

func _run() -> void:
	if not _prepare():
		return
	var options := root.get_node("GameOptions")
	options.path = saves.save_path.get_basename() + "_options.cfg"
	options.load_preferences()
	var perks := root.get_node("PerkSystem")
	var debug = load("res://scripts/globals/debug_mode.gd")
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames()
	var player := current_scene.get_node("Player")
	var st := player.get_node("Stats")
	var inv := player.get_node("Inventory")
	var cross := current_scene.get_node("HUD/Root/Crosshair")
	_check(st.total_skill_points() == 10 and st.skill_points == 0, "só os pontos de criação")
	_check(perks.points == 0 and inv.gold == 0, "sem bônus automáticos")
	_check(options.xp_multiplier == 1.0 and cross.visible and not debug.godmode, "opções iniciais")
	options.xp_multiplier = 0.25
	player._on_enemy_killed(null, 25)
	_check(st.xp == 6, "um quarto de XP pendente")
	_check(saves.save_game(), "salva fração")
	player._on_enemy_killed(null, 25)
	_check(saves.load_game(), "lê fração")
	player._on_enemy_killed(null, 25)
	_check(st.xp == 12, "XP de dois inimigos")
	for i in 2:
		player._on_enemy_killed(null, 25)
	_check(st.xp == 25, "fração preservada na carga")
	root.get_node("QuestLog")._apply_reward("rat_problem")
	_check(st.xp == 25 + int(root.get_node("QuestDB").reward("rat_problem").xp / 4.0), "missão concede um quarto do XP")
	st._xp_fraction = 0.0
	player._on_enemy_killed(null, (st.xp_to_next_level() - st.xp) * 4)
	_check(st.level == 2 and st.xp == 0 and st.skill_points == 1 and perks.points == 2, "nível normal")
	await _key(KEY_ESCAPE)
	await _click("Opções")
	await _shot("opcoes")
	await _click("Crosshair")
	await _check_view(options)
	_check(_menu().find_child("xp", true, false) == null, "XP saiu das opções")
	await _check_video(options)
	await _click("Recursos de teste")
	await _shot("recursos")
	await _click("less_xp")
	_check(options.xp_multiplier == 0.2 and options.rate_label() == "20%", "desce 5%")
	for i in 5:
		await _click("less_xp")
	_check(options.xp_multiplier == 0.05, "limite inferior de XP")
	await _click("more_xp")
	_check(options.xp_multiplier == 0.1, "sobe 5%")
	for i in 18:
		await _click("more_xp")
	_check(options.xp_multiplier == 1.0, "ritmo original")
	await _hold("more_xp", 0.9)
	_check(options.xp_multiplier >= 1.2, "segurar repete (%s)" % options.rate_label())
	var held: float = options.xp_multiplier
	await _wait_frames()
	_check(options.xp_multiplier == held, "soltar para")
	options.xp_multiplier = 1.0
	options.save_preferences()
	await _click("Godmode")
	var hp: int = st.hp
	st.take_damage(20)
	_check(debug.godmode and st.hp == hp and st.spend_mana(99999), "godmode ligado")
	await _click("Godmode")
	st.take_damage(20)
	_check(not debug.godmode and st.hp < hp, "godmode desligado")
	await _click("Ouro10000")
	await _click("Talentos50")
	await _click("Skills10")
	_check(inv.gold == 10050 and perks.points == 52 and st.skill_points == 11, "recursos independentes")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	_check(not paused and not cross.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "cursor normal sem mira")
	options.xp_multiplier = 2.0
	options.show_crosshair = true
	options.load_preferences()
	_check(options.xp_multiplier == 1.0 and not options.show_crosshair, "opções persistentes")
	player._on_enemy_killed(null, 25)
	_check(st.xp == 25, "XP normal a 1×")
	await _key(KEY_F12)
	_check(debug.godmode, "atalho F12")
	await _key(KEY_ESCAPE)
	await _click("Opções")
	await _click("Crosshair")
	for i in 40:
		options.change_xp(1)
	_check(options.xp_multiplier == 3.0, "XP aumentado sem erro de arredondamento")
	await _click("Recursos de teste")
	await _click("Godmode")
	await _click("Níveis5")
	_check(st.level == 7 and st.skill_points == 16 and perks.points == 62, "níveis exatos com multiplicador")
	await _click("Voltar")
	await _click("Voltar")
	await _click("Continuar")
	player._on_enemy_killed(null, 25)
	_check(st.xp == 75 and cross.visible, "mira ligada e XP triplo")
	_check(saves.save_game() and saves.load_game(), "salva e carrega recursos")
	_check(st.level == 7 and st.skill_points == 16 and perks.points == 62 and inv.gold == 10050, "recursos mantidos")
	await _key(KEY_ESCAPE)
	await _click("Opções")
	options.change_xp(500)
	await _click("Recursos de teste")
	await _click("more_xp")
	_check(options.xp_multiplier == 10.0, "limite superior de XP")
	_check(options.clean_rate(0.75) == 0.75 and options.clean_rate(1.234) == 1.25, "preferência antiga preservada")
	await _click("Itens lendários")
	var legendary_ids = root.get_node("ItemDB").legendaries()
	_check(legendary_ids.size() > 0 and inv.has_item(legendary_ids[0]), "lendários na mochila")
	await _click("Itens lendários")
	_check(_menu().find_child("Result", true, false).text == "Lendários  +0", "sem duplicar lendários")
	await _check_map_preview()
	print("check_options: %d falha(s)" % failures)
	quit(1 if failures else 0)

func _check_view(options: Node) -> void:
	var cam := current_scene.get_node("Player/Camera2D") as Camera2D
	_check(options.view == 100 and is_equal_approx(cam.zoom.x, 4.0 / 3.0), "visão normal")
	await _click("more_view")
	_check(options.view == 110 and is_equal_approx(cam.zoom.x, 4.0 / 3.0 / 1.1), "visão maior afasta a câmera")
	for i in 9:
		await _click("more_view")
	_check(options.view == 150 and is_equal_approx(cam.zoom.x, 4.0 / 3.0 / 1.5), "limite de afastar")
	await _shot("visao_150")
	for i in 12:
		await _click("less_view")
	_check(options.view == 50, "limite de aproximar")
	options.view = 100
	options.load_preferences()
	_check(options.view == 50 and is_equal_approx(cam.zoom.x, 4.0 / 3.0 / 0.5), "visão persistente")
	options.view = 100
	options.save_preferences()
	_check(is_equal_approx(cam.zoom.x, 4.0 / 3.0), "volta ao normal")
	_check(options.impact, "tremor e pausa começam ligados")
	await _click("Impact")
	options.impact = true
	options.load_preferences()
	_check(not options.impact, "tremor e pausa desligados persistem")
	await _click("Impact")
	_check(not options.click_move, "andar com o mouse começa desligado")
	await _click("ClickMove")
	options.click_move = false
	options.load_preferences()
	_check(options.click_move, "andar com o mouse persiste")
	await _click("ClickMove")
	# O valor das versões anteriores media por outra escala.
	var old := ConfigFile.new()
	old.load(options.path)
	old.erase_section_key("game", "fov")
	old.set_value("game", "view", 150)
	old.save(options.path)
	options.load_preferences()
	_check(options.view == 100 and not options.click_move, "campo de visão antigo volta a 100%")
	options.save_preferences()

## Nos testes sem janela só a escala muda; os modos de verdade ficam para
## a execução com tela.
func _check_video(options: Node) -> void:
	var screen: Node = options.screen
	await _click("Vídeo")
	await _shot("video")
	var apply := _button("Aplicar")
	_check(apply.disabled and _text("mode") == "Janela" and _text("shape") == "Automática" and _text("resolution") == "Automática", "vídeo padrão")
	await _click("less_mode")
	await _click("less_mode")
	_check(_text("mode") == "Tela cheia" and not apply.disabled and screen.mode == "window", "nada muda antes de aplicar")
	await _click("Voltar")
	await _click("Vídeo")
	_check(_text("mode") == "Janela" and _button("Aplicar").disabled, "voltar descarta a escolha")
	for wanted: String in ["16:9", "16:10", "21:9", "4:3"]:
		await _click("more_shape")
		_check(_text("shape") == wanted, "proporção " + wanted)
		if wanted == "21:9":
			for i in 3:
				await _click("more_resolution")
			_check(_text("resolution") == "2560 × 1080", "resolução ultralarga (%s)" % _text("resolution"))
	_check(_text("resolution") == "1400 × 1050" , "a proporção nova pega a altura mais próxima (%s)" % _text("resolution"))
	await _click("more_mode")
	_check(_text("mode") == "Tela cheia", "a lista dá a volta")
	await _click("Aplicar")
	_check(screen.mode == "fullscreen" and screen.shape == "4:3" and screen.resolution == Vector2i(1400, 1050) and _button("Aplicar").disabled, "aplica")
	if DisplayServer.get_name() == "headless":
		await _check_shapes(screen)
	screen.mode = "window"
	screen.resolution = screen.AUTO
	options.load_preferences()
	_check(screen.mode == "fullscreen" and screen.resolution == Vector2i(1400, 1050), "vídeo persistente")
	var broken := ConfigFile.new()
	broken.set_value("display", "mode", 7)
	broken.set_value("display", "shape", "1:1")
	broken.set_value("display", "resolution", Vector2i(1, 1))
	screen.read(broken)
	_check(screen.mode == "window" and screen.shape == "auto" and screen.resolution == screen.AUTO, "arquivo estragado volta ao padrão")
	await screen.apply()
	options.save_preferences()
	await _click("Voltar")

## A tela lógica nunca fica menor que 1280 × 720, seja qual for a forma.
func _check_shapes(screen: Node) -> void:
	for c: Array in [
		[Vector2i(1920, 1080), "auto", Vector2i.ZERO, Vector2(1280, 720)],
		[Vector2i(1366, 768), "auto", Vector2i.ZERO, Vector2(1280, 720)],
		[Vector2i(1280, 800), "auto", Vector2i.ZERO, Vector2(1280, 800)],
		[Vector2i(3440, 1440), "auto", Vector2i.ZERO, Vector2(1720, 720)],
		[Vector2i(5120, 1440), "auto", Vector2i.ZERO, Vector2(1728, 720)],
		[Vector2i(1000, 1000), "auto", Vector2i.ZERO, Vector2(1280, 960)],
		[Vector2i(1920, 1080), "4:3", Vector2i(1280, 960), Vector2(1280, 960)],
		[Vector2i(1920, 1080), "21:9", Vector2i(2560, 1080), Vector2(1707, 720)],
	]:
		screen.shape = c[1]
		screen.resolution = c[2]
		root.size = c[0]
		await screen.apply()
		await _wait_frames(3)
		var got := root.get_visible_rect().size
		_check(absf(got.x - c[3].x) <= 1.0 and absf(got.y - c[3].y) <= 1.0, "%s em %s: tela lógica %s" % [c[1], c[0], got])
		await _shot("video em %s" % c[0])
	root.size = Vector2i(1280, 720)
	screen.shape = "4:3"
	screen.resolution = Vector2i(1400, 1050)
	await _wait_frames(3)

func _text(id: String) -> String:
	return _menu().find_child(id, true, false).text

func _hold(id: String, seconds: float) -> void:
	var button := _menu().find_child(id, true, false) as Button
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = button.get_global_rect().get_center()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse, true)
		await create_timer(seconds if down else 0.05, true, false, true).timeout

func _check_map_preview() -> void:
	var debug = load("res://scripts/globals/debug_mode.gd")
	var travel = load("res://scripts/world/travel.gd")
	var fog := root.get_node("MapFog")
	var world := root.get_node("WorldManager")
	var map := current_scene.get_node("HUD/WorldMap")
	var mini := current_scene.get_node("HUD/Root/Minimap")
	var toggle := _menu().find_child("RevealMap", true, false) as Button
	# A criação e o retorno de uma dungeon usam células vizinhas. Inclui o
	# ponto de retorno antes da comparação para isolar o efeito da opção.
	var spawn: Node2D = current_scene.get_node("World/PlayerSpawn")
	fog.reveal("overworld", root.get_node("Grid").world_to_cell(spawn.global_position))
	var seen: Dictionary = fog.serialize()
	_check(not debug.reveal_map and toggle.text == "Desligado", "mapa oculto por padrão")
	# Clique real, seguido de confirmação no teclado e no controle.
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = toggle.get_global_rect().get_center()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse, true)
		await process_frame
	_check(debug.reveal_map and toggle.text == "Ligado", "revelar com mouse")
	toggle.grab_focus()
	await _key(KEY_ENTER)
	_check(not debug.reveal_map, "ocultar com teclado")
	for down in [true, false]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A
		pad.pressed = down
		root.push_input(pad)
		await process_frame
	_check(debug.reveal_map, "revelar com controle")
	await _shot("opcoes_revelar")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	mini.set_mode(mini.Mode.BIG)
	await _wait_frames()
	await _shot("minimapa_revelado")
	await _key(KEY_M)
	_check(map.is_open() and map._fog_tex == null and map._info.text.contains("Mapa revelado"), "mapa aberto sem névoa")
	map.zoom_by(0.01)
	await _wait_frames()
	await _shot("mapa_revelado")
	_check(fog.serialize() == seen and not travel.is_open(self, "cart", "fortefrio"), "progresso e viagens intactos")
	map.close()
	_check(saves.save_game() and saves.load_game(), "salvar e carregar com a prévia ligada")
	await _wait_frames()
	_check(fog.serialize() == seen and debug.reveal_map, "save preserva apenas a exploração real")
	for id in ["cave", "dg_tumba"]:
		world.load_map_now(id)
		await _wait_frames()
		map.open()
		await _wait_frames()
		_check(map._map_id == id and map._fog_tex == null, "mapa revelado em " + id)
		await _shot(id + "_revelado")
		map.close()
	world.load_map_now("overworld")
	await _wait_frames()
	await _key(KEY_ESCAPE)
	await _click("Opções")
	await _click("Recursos de teste")
	await _click("RevealMap")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	map.open()
	await _wait_frames()
	_check(not debug.reveal_map and map._fog_tex != null and not map._info.text.contains("Mapa revelado"), "volta da névoa")
	_check(fog.serialize().maps.overworld == seen.maps.overworld, "descobertas do mundo preservadas")
	await _shot("mapa_normal")
	map.close()
	current_scene.queue_free()
	root.get_node("GameAudio").stop_all()
	await create_timer(0.2, true, false, true).timeout
