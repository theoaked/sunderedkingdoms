extends SceneTree
## Idioma e nome do jogador. Roda sem argumentos de idioma:
## Godot --headless --path . --script res://tools/check_i18n.gd -- --save-path=<pasta temporária>/
## O que falta traduzir nas tabelas é com `python tools/i18n.py check`.

var failures := 0
var table := {}
var english := {}

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FALHOU: ", what)

func _wait(count := 5) -> void:
	for i in count:
		await process_frame

func _run() -> void:
	var saves := root.get_node("SaveSystem")
	if saves.is_default_path():
		printerr("Use --save-path em uma pasta temporária.")
		quit(1)
		return
	for file in DirAccess.get_files_at("res://data/i18n/en"):
		if file.ends_with(".json"):
			table.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/en/" + file)))
	for key: String in table:
		english[table[key]] = true
	_names()
	await _switching()
	await _playing(saves)
	print("i18n: %d falha(s)" % failures)
	quit(1 if failures else 0)

## Classe do jogo carregada em execução: citada direto, compilaria antes de os
## autoloads existirem.
func _class(id: String) -> GDScript:
	for info in ProjectSettings.get_global_class_list():
		if info["class"] == StringName(id):
			return load(info.path)
	return null

# ------------------------------------------------------------------ memória

## Textos guardados em autoloads e em variáveis estáticas: {onde: texto}.
func _memory() -> Dictionary:
	var out := {}
	for node in root.get_children():
		if node.get_script() and node != current_scene:
			for p in node.get_property_list():
				if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
					_collect(node.get(p.name), "%s.%s" % [node.name, p.name], out, 0)
	for info in ProjectSettings.get_global_class_list():
		if info["class"] == &"Lang":
			continue
		var script: GDScript = load(info.path)
		for p in script.get_property_list():
			var value: Variant = script.get(p.name)
			if value is Dictionary or value is Array:
				_collect(value, "%s.%s" % [info["class"], p.name], out, 0)
	return out

func _collect(value: Variant, at: String, out: Dictionary, depth: int) -> void:
	if value is String:
		out[at] = value
	elif depth < 12 and value is Dictionary:
		for key: Variant in value:
			# Condições e desenhos não são texto (ver Lang.SKIP_KEYS).
			if not key is String or not key in Lang.SKIP_KEYS:
				_collect(value[key], "%s/%s" % [at, key], out, depth + 1)
	elif depth < 12 and value is Array:
		for i in value.size():
			_collect(value[i], "%s/%d" % [at, i], out, depth + 1)

func _portuguese(text: String) -> bool:
	if not table.has(text) or table[text] == text or english.has(text):
		return false
	# Palavra solta em minúscula, nos dados, é id.
	return not (text == text.to_lower() and text.is_valid_ascii_identifier())

func _check_title(expected: String) -> void:
	_check(root.title == expected, "título da janela: " + expected)
	_check(Lang.game_title() == expected, "título do prólogo: " + expected)
	var labels := current_scene.find_children("*", "Label", true, false)
	_check(labels.any(func(label: Label) -> bool: return label.text.replace("\n", " ") == expected), "título do menu: " + expected)

func _switching() -> void:
	change_scene_to_file("res://scenes/ui/start_menu.tscn")
	await _wait()
	_check(Lang.code() == "pt", "começa em português")
	_check_title("Reinos Partidos")
	# Enche os caches que só nascem quando alguém pergunta.
	_class("Respawn").nearest("overworld", Vector2i.ZERO)
	_class("DebugMode").reveal_map = true
	_class("MapIcons").known_places("overworld")
	_class("StoryWorld").cast()
	_class("FinaleMap").all()
	_class("Contracts").data()
	_class("Travel").config()
	_class("RoadEvents").data()
	_class("SkillUI").skill_name("blades")
	_class("LpcAppearance").appearance_options("skin")
	_class("WeaponTypes").all_ids()
	var before := _memory()
	_check(before.size() > 9000, "há textos na memória (%d)" % before.size())
	var button := current_scene.find_child("Language", true, false) as Button
	button.pressed.emit()
	await _wait()
	_check(Lang.code() == "en", "o botão troca para inglês")
	_check_title("Sundered Realms")
	_check(current_scene.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "New game"), "menu em inglês")
	var config := ConfigFile.new()
	config.load(SaveLocation.options())
	_check(config.get_value("game", "language", "") == "en", "preferência gravada")
	var memory := _memory()
	var left := memory.keys().filter(func(at: String) -> bool: return _portuguese(memory[at]))
	_check(left.is_empty(), "%d textos ficaram em português na memória: %s" % [left.size(), left.slice(0, 12)])
	_check(_class("Respawn").nearest("overworld", Vector2i.ZERO).name == "Oakbastion", "nome da cidade ao renascer")
	current_scene.find_child("Language", true, false).pressed.emit()
	await _wait()
	_check_title("Reinos Partidos")
	_class("Respawn").nearest("overworld", Vector2i.ZERO)
	_class("MapIcons").known_places("overworld")
	var after := _memory()
	var changed := before.keys().filter(func(at: String) -> bool: return not at.begins_with("GameOptions") and after.get(at) != before[at])
	_check(changed.is_empty(), "%d textos não voltaram ao português: %s" % [changed.size(), changed.slice(0, 12)])

# ------------------------------------------------------------------ nome

func _names() -> void:
	var state := root.get_node("GameState")
	_check(state.hero_name() == "Viajante", "sem nome, é Viajante")
	for pair: Array in [["  Ana   Luz ", "Ana Luz"], ["[b]Zé%s{x}[/b]", "bZésxb"], ["D'Ávila-2", "D'Ávila-2"], ["   ", ""], ["Bartolomeu Alexandrino", "Bartolomeu Alexa"]]:
		_check(state.clean_name(pair[0]) == pair[1], "nome %s vira %s" % [pair, state.clean_name(pair[0])])

func _intro() -> void:
	var intro := current_scene.get_node("Prologue")
	for i in intro.PAGES.size():
		var source: String = intro.PAGES[i].text
		var caption: String = intro.caption(i)
		_check(caption != source and caption == table.get(source), "legenda em inglês %d" % (i+1))
		_check(caption.count("\n") == 1, "duas linhas na legenda %d" % (i+1))
		if intro.PAGES[i].has("second"):
			var next: String = intro.caption(i, intro.PAGE_TIME * .75)
			_check(next != caption and next == table.get(intro.PAGES[i].second), "segunda legenda em inglês")
			_check(next.count("\n") == 1, "duas linhas na segunda legenda")
	_check(intro.DISPLAY.get_string_size(Lang.game_title(), HORIZONTAL_ALIGNMENT_LEFT, -1, 117).x < 1280, "título cabe na abertura")
	intro._skip = intro.elapsed
	for i in 120:
		if current_scene.has_node("ClassSelect"):
			break
		await process_frame

func _playing(saves: Node) -> void:
	var state := root.get_node("GameState")
	Lang.use("en")
	current_scene._title()
	current_scene._launch(0)
	await _wait(12)
	await _intro()
	var creation := current_scene.get_node("ClassSelect")
	var field: LineEdit = creation.name_field
	field.open_pad()
	await _wait()
	for letter: String in ["A", "N", "A"]:
		field._keys.filter(func(b: Button) -> bool: return b.get_meta("letter") == letter)[0].pressed.emit()
	field._type(" ")
	field._type("L")
	field._erase()
	_check(field.text == "Ana ", "quadro de letras escreve (%s)" % field.text)
	field.close_pad()
	creation._on_chosen("knight")
	_check(state.player_name == "Ana", "nome vai para a partida")
	for i in 400:
		if current_scene.get_node("DialoguePanel").visible:
			break
		await process_frame
	await _wait()
	var player := get_first_node_in_group("player")
	_check(player.get_node("NameTag").get_child(0).text == "Ana", "nome sobre a cabeça")
	current_scene.get_node("DialoguePanel")._close()
	await _wait()
	_check(current_scene.get_node("DialoguePanel")._format("Oi, {player}!") == "Oi, Ana!", "fala com o nome")
	var menu := get_first_node_in_group("character_menu")
	for tab: String in menu.TAB_IDS:
		menu.open_tab(tab)
		await _wait(3)
		_screen("aba " + tab)
	menu.close()
	_screen("mundo")
	_check(saves.save_game(2), "salva")
	var data: Dictionary = saves.read_slot(2)
	_check(data.name == "Ana" and data.map_name == "Reinos Partidos", "save guarda o nome e o lugar em português")
	var pause := current_scene.get_node("SaveMenu")
	pause.open_slots(false)
	_check(pause.get_tab_content().find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with("Ana  ·  ")), "nome no espaço de save")
	_screen("espaços")
	pause._options()
	_screen("opções")
	pause._rename()
	var again := pause.get_tab_content().find_child("NameField", true, false) as LineEdit
	again.text = "Léo"
	again.text_submitted.emit(again.text)
	await _wait()
	_check(state.player_name == "Léo" and player.get_node("NameTag").get_child(0).text == "Léo", "mudar o nome")
	pause._resume()
	# Save anterior a esta versão: sem nome.
	data.erase("name")
	_check(saves.restore_game(data, 2) and state.hero_name() == "Traveler", "save antigo fica sem nome")
	Lang.use("pt")

## Nenhum texto visível inteiro em português.
func _screen(where: String) -> void:
	var left := {}
	for control: Control in root.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree():
			continue
		for key: String in ["text", "tooltip_text", "placeholder_text"]:
			var text: Variant = control.get(key)
			if text is String and (_portuguese(text) or RegEx.create_from_string("(?i)\\b(você|não|para|uma|com|missão|nível|dos|das|está)\\b").search(text)):
				left[text] = control.name
	_check(left.is_empty(), "%s: em português: %s" % [where, left.keys().slice(0, 10)])
