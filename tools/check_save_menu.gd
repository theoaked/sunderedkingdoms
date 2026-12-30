extends SceneTree
## Godot --headless --path . --script res://tools/check_save_menu.gd -- --save-path=<pasta temporária>/

var saves: Node
var shots := ""
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _wait_frames(count := 5) -> void:
	for i in count:
		await process_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FALHOU: ", what)

func _shot(file: String) -> void:
	var tabs := get_first_node_in_group("character_menu")
	if tabs and tabs.is_tab_open("system"):
		await _wait_frames(2)
		var box: Control = tabs.get_provider("system").get("_panel")
		var page: Rect2 = tabs.get_page("system").get_parent().get_global_rect()
		_check(page.encloses(box.get_global_rect()), "%s cabe na aba (%s em %s)" % [file, box.size, page.size])
	if not shots.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join(file + ".png"))

func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev)
		await process_frame
	await _wait_frames()

func _click(text: String) -> void:
	for b in _menu().find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (b.text == text or b.name == text):
			b.pressed.emit()
			await _wait_frames(9)
			return
	printerr("Botão ausente: ", text)
	quit(1)
	await process_frame

## Pula a abertura e espera a criação de personagem.
func _skip_intro() -> void:
	await _key(KEY_ESCAPE)
	for i in 300:
		if current_scene.has_node("ClassSelect"):
			break
		await process_frame
	await _wait_frames()

func _prepare() -> bool:
	saves = root.get_node("SaveSystem")
	if saves.is_default_path():
		printerr("Use --save-path em uma pasta temporária.")
		quit(1)
		return false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	saves.save_path = saves.save_path.get_base_dir().path_join("partida_%d.json" % Time.get_ticks_usec())
	root.size = Vector2i(1280, 720)
	return true

func _run() -> void:
	if not _prepare():
		return
	var state := root.get_node("GameState")
	change_scene_to_file("res://scenes/ui/start_menu.tscn")
	await _wait_frames()
	await _shot("inicio")
	await _key(KEY_ENTER)
	await _wait_frames()
	_check(paused and current_scene.has_node("Prologue") and not current_scene.has_node("ClassSelect"), "abertura antes da criação")
	await _skip_intro()
	_check(paused and current_scene.has_node("ClassSelect"), "criação de personagem depois da abertura")
	await _shot("criacao")
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	for i in 200:
		if current_scene.get_node("DialoguePanel").visible:
			break
		await process_frame
	_check(current_scene.get_node("DialoguePanel").visible, "bilhete de abertura")
	await _key(KEY_ENTER)
	_check(not paused and saves.active_slot == 0, "nova partida sem espaço ativo")
	state.set_flag("teste", "primeiro")
	await _key(KEY_F5)
	_check(not paused and saves.active_slot == 1, "primeiro salvamento no primeiro espaço livre")
	var original := FileAccess.get_file_as_bytes(saves.save_path)
	await _key(KEY_I)
	var character := get_first_node_in_group("character_menu")
	character.find_child("Tab_system", true, false).pressed.emit()
	await _wait_frames()
	_check(paused and character.current_tab() == "system" and _button("Continuar") != null, "a pausa é uma aba do menu")
	await _key(KEY_ESCAPE)
	_check(not paused and not character.visible, "Esc retoma o jogo")
	await _key(KEY_ESCAPE)
	_check(paused and character.current_tab() == "system", "Esc abre direto na aba Sistema")
	await _click("Opções")
	await _key(KEY_ESCAPE)
	_check(character.current_tab() == "system" and _button("Continuar") != null, "Esc nas opções volta uma página")
	await _click("Opções")
	await _key(KEY_Q)
	_check(character.current_tab() == "ranks", "Q sai da aba Sistema")
	await _key(KEY_E)
	_check(character.current_tab() == "system" and _button("Continuar") != null, "a aba reabre na primeira página")
	await _click("Continuar")
	_check(not paused and not character.visible, "Continuar fecha o menu")
	var world := root.get_node("WorldManager")
	world.load_map_now("crypt")
	await _wait_frames()
	state.set_flag("teste", "segundo")
	await _key(KEY_ESCAPE)
	await _shot("pausa")
	var save_button := _button("Salvar")
	var load_button := _button("Carregar")
	_check(is_equal_approx(save_button.global_position.y, load_button.global_position.y)
		and is_equal_approx(save_button.size.x, load_button.size.x), "salvar e carregar na mesma linha")
	_check(_button("Mudar o nome") == null, "mudar o nome saiu da pausa")
	# Uma cópia em outro espaço faz o papel de outro personagem.
	saves.active_slot = 2
	await _click("Salvar")
	_check(not paused and saves.has_save(2) and FileAccess.get_file_as_bytes(saves.save_path) == original, "cada personagem no seu espaço")
	state.set_flag("teste", "rápido")
	await _key(KEY_F5)
	state.set_flag("teste", "alterado")
	await _key(KEY_F9)
	_check(state.get_flag("teste") == "rápido", "F5 e F9 no espaço 2")
	_check(FileAccess.get_file_as_bytes(saves.save_path) == original, "save original intacto")
	await _key(KEY_ESCAPE)
	await _click("Carregar")
	await _shot("partidas")
	await _click("Slot1")
	await _click("Carregar partida")
	_check(not paused and state.get_flag("teste") == "primeiro" and saves.active_slot == 1
		and world.current_map_id == "overworld", "troca de partida")
	_write(saves.slot_path(3), "{")
	await _key(KEY_ESCAPE)
	await _click("Carregar")
	_check(_menu().find_child("Slot3", true, false).disabled, "ignora arquivo inválido")
	await _click("EraseSlot3")
	await _click("Apagar")
	_check(not saves.has_save(3) and _menu().find_child("Slot3", true, false) == null, "apaga arquivo inválido")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _autosaves(state)
	await _full_list(state)
	await _key(KEY_ESCAPE)
	await _click("Menu inicial")
	await _click("Voltar ao início")
	_check(paused and current_scene.name == "StartMenu", "volta ao início")
	await _click("Novo jogo")
	_check(not state.quest_flags.has("teste") and saves.active_slot == 0, "sem progresso herdado")
	await _skip_intro()
	await _key(KEY_ESCAPE)
	await _click("Carregar")
	await _shot("carregar")
	await _click("Slot2")
	_check(not paused and state.get_flag("teste") == "rápido" and saves.active_slot == 2
		and world.current_map_id == "crypt", "carregar pelo início na cripta")
	# Apagar tudo pelo menu inicial.
	await _key(KEY_ESCAPE)
	await _click("Menu inicial")
	await _click("Voltar ao início")
	for slot in range(1, saves.SLOT_COUNT + 1):
		if saves.saves_of(slot).is_empty():
			continue
		await _click("Carregar")
		await _click("EraseSlot%d" % slot)
		await _click("Apagar")
		if not current_scene.find_child("Language", true, false):
			await _key(KEY_ESCAPE)
	_check(_button("Carregar").disabled and saves.free_slot() == 1, "lista vazia desliga o Carregar")
	print("check_save_menu: %d falha(s)" % failures)
	quit(1 if failures else 0)

## Aba Sistema dentro do jogo; fora dele, o menu inicial.
func _menu() -> Node:
	var menu := get_first_node_in_group("character_menu")
	return menu.get_page("system") if menu else current_scene

func _button(text: String) -> Button:
	for b in _menu().find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text == text:
			return b
	return null

func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _flag_of(slot: int, auto: int) -> String:
	return String(saves.read_slot(slot, auto).get("flags", {}).get("teste", ""))

func _autosaves(state: Node) -> void:
	var auto := current_scene.get_node("AutoSave")
	var manual := FileAccess.get_file_as_bytes(saves.slot_path(1))
	_check(is_equal_approx(auto.wait_time, 300.0) and not auto.is_stopped(), "automático a cada 5 minutos")
	auto._due()
	_check(saves.saves_of(1) == ([0] as Array[int]), "desligado nos testes por script")
	load("res://scripts/globals/auto_save.gd").enabled = true
	for value in ["a", "b", "c", "d"]:
		state.set_flag("teste", value)
		auto._due()
	_check(saves.saves_of(1) == ([0, 1, 2, 3] as Array[int]) and _flag_of(1, 1) == "d" and _flag_of(1, 2) == "c" and _flag_of(1, 3) == "b", "três automáticos, o mais velho sai")
	_check(FileAccess.get_file_as_bytes(saves.slot_path(1)) == manual, "automático não toca no save manual")
	# Em combate, espera; caído, não salva.
	var player := get_first_node_in_group("player")
	player.triggers._combat = 5.0
	state.set_flag("teste", "luta")
	auto._due()
	_check(_flag_of(1, 1) == "d" and is_equal_approx(auto.wait_time, auto.RETRY), "espera a luta acabar")
	player.triggers._combat = 0.0
	auto._due()
	_check(_flag_of(1, 1) == "luta" and is_equal_approx(auto.wait_time, auto.EVERY), "salva depois da luta")
	paused = true
	var left: float = auto.time_left
	await create_timer(0.3).timeout
	_check(is_equal_approx(auto.time_left, left), "a pausa para a contagem")
	paused = false
	await _key(KEY_ESCAPE)
	await _click("Carregar")
	await _click("Slot1")
	await _shot("personagem")
	_check(_menu().find_children("auto*", "Button", true, false).size() == 4, "manual e três automáticos na lista")
	await _click("Eraseauto2")
	await _click("Cancelar")
	_check(saves.has_save(1, 2), "cancelar não apaga")
	await _click("Eraseauto2")
	await _shot("apagar")
	await _click("Apagar")
	_check(saves.saves_of(1) == ([0, 1, 3] as Array[int]), "apaga só um automático")
	await _click("auto3")
	await _click("Carregar partida")
	_check(state.get_flag("teste") == "c" and saves.active_slot == 1, "carrega um automático")
	auto = current_scene.get_node("AutoSave")
	state.set_flag("teste", "e")
	auto._due()
	_check(_flag_of(1, 1) == "e" and _flag_of(1, 2) == "luta" and _flag_of(1, 3) == "c", "automático ocupa a vaga aberta")
	# Sem o manual, F9 volta ao automático mais novo.
	var kept := FileAccess.get_file_as_string(saves.slot_path(1))
	saves.erase(1)
	state.set_flag("teste", "perdido")
	await _key(KEY_F9)
	_check(state.get_flag("teste") == "e" and saves.active_slot == 1, "F9 sem save manual")
	_write(saves.slot_path(1), kept)

## Personagem novo com os dez espaços ocupados.
func _full_list(state: Node) -> void:
	var copy := FileAccess.get_file_as_string(saves.slot_path(1))
	for slot in range(3, 11):
		_check(saves.free_slot() == slot, "espaço %d livre" % slot)
		_write(saves.slot_path(slot), copy)
	_write(saves.slot_path(4, 1), copy)
	_check(saves.free_slot() == 0 and saves.slot_path(11).is_empty(), "dez personagens")
	saves.active_slot = 0
	state.set_flag("teste", "novo")
	current_scene.get_node("AutoSave")._due()
	_check(saves.active_slot == 0 and _flag_of(1, 1) == "e", "lista cheia: o automático não toma o lugar de ninguém")
	load("res://scripts/globals/auto_save.gd").enabled = false
	await _key(KEY_F5)
	await _shot("lista_cheia")
	_check(paused and _menu().find_children("Slot*", "Button", true, false).size() == 10, "escolhe quem sai")
	await _click("Slot4")
	await _key(KEY_ESCAPE)
	_check(_flag_of(4, 0) == "primeiro", "cancelar preserva o personagem")
	await _click("Slot4")
	await _click("Salvar por cima")
	_check(not paused and saves.active_slot == 4 and _flag_of(4, 0) == "novo" and saves.saves_of(4) == ([0] as Array[int]), "o novo fica sem os automáticos do antigo")
	saves.erase_character(4)
	_check(saves.active_slot == 0, "apagar o personagem atual libera o espaço")
	saves.autosave()
	_check(saves.active_slot == 4 and saves.saves_of(4) == ([1] as Array[int]), "automático de personagem ainda sem save")
