extends SceneTree
## Checagem da aba Skills (distribuição + arquétipo) e do selo do HUD com
## pontos de skill e de talento. A roda de talentos é de check_skill_wheel.gd.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_ui_v9.gd -- --save-path=<tmp>/
##
## Opcional (sem --headless): `--shots=<pasta>` salva screenshots das abas.
##
## Confere: a aba Skills gasta ponto e atualiza, arquétipo exibido com o "por
## quê" (perfis sintéticos e data/archetypes.json), teclado e gamepad (eventos
## simulados), selo do HUD, e nada cortado em 1280×720.
##
## Recusa rodar no save padrão. Sai com código 1 se algo falhar.

var _fails: Array[String] = []
var _oks := 0
var _started := false
var _frames := 0
var _main: Node
var _shots := ""
var _synthetic_stats := false

const STATS_SHIM := """extends "res://scripts/combat/stats.gd"
signal skills_changed
const SKILL_CAP := 100
var skill_points: int = 0
var _test_skills: Dictionary = {}
func get_skill(id: String) -> int:
	return int(_test_skills.get(id, 0))
func skill_mult(id: String) -> float:
	return 1.0 + 0.02 * get_skill(id)
func spend_skill_point(id: String) -> bool:
	if skill_points <= 0 or get_skill(id) >= SKILL_CAP:
		return false
	skill_points -= 1
	_test_skills[id] = get_skill(id) + 1
	skills_changed.emit()
	return true
"""

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames > 60000:
		printerr("check_ui_v9: tempo esgotado")
		quit(1)
	if not _started:
		_started = true
		_run.call_deferred()
	return false

func _g(n: String) -> Node:
	return root.get_node("/root/" + n)

func _check(cond: bool, msg: String) -> void:
	if cond:
		_oks += 1
	else:
		_fails.append(msg)
		printerr("FALHOU: ", msg)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _shot(file: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(4)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_shots.path_join(file))
	print("screenshot: ", _shots.path_join(file))

func _key(code: Key, ctrl := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.ctrl_pressed = ctrl
		ev.pressed = pressed
		root.push_input(ev)
	await _wait(2)

func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.device = 0
		ev.pressed = pressed
		root.push_input(ev)
	await _wait(2)

func _focus() -> Control:
	return root.gui_get_focus_owner()

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_ui_v9: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	await _new_game()
	await _check_skills_tab()
	await _check_hud_seal()
	await _check_fit()
	await _screens()
	await _check_real_data()
	_g("SaveSystem").delete_save()
	if is_instance_valid(_main):
		_main.queue_free()
	await _wait(3)
	print("check_ui_v9: %d ok, %d falha(s) (stats sintético: %s)" % [_oks, _fails.size(), _synthetic_stats])
	quit(0 if _fails.is_empty() else 1)

# --- preparação --------------------------------------------------------------

func _new_game() -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	paused = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	# Stats sem a API do S: troca pelo script de teste ANTES de entrar na
	# árvore (ninguém conectou nada ainda).
	var st: Node = _main.get_node("Player/Stats")
	if not st.has_method("get_skill"):
		var s := GDScript.new()
		s.source_code = STATS_SHIM
		s.reload()
		st.set_script(s)
		_synthetic_stats = true
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	for c in _main.get_children():
		if c.has_signal("class_chosen"):
			c._on_chosen("knight")
	await _wait(4)
	paused = false
	await _wait(2)

func _stats() -> Node:
	return get_first_node_in_group("player").get_node("Stats")

func _menu() -> Node:
	return get_first_node_in_group("character_menu")

func _skills_tab() -> Node:
	return _menu().get_provider("skills")

# --- aba Skills --------------------------------------------------------------

func _check_skills_tab() -> void:
	print("=== aba Skills")
	var m := _menu()
	var st := _stats()
	st.skill_points = 4
	if st.has_signal("skills_changed"):
		st.emit_signal("skills_changed")
	m.open_tab("skills")
	await _wait(3)
	var tab := _skills_tab()
	_check(tab._rows.size() == 10, "10 skills listadas")
	_check(not tab._api_warning.visible, "API de skills encontrada")
	_check(tab._points_label.text == "Pontos de skill: 4", "pontos livres no topo (%s)" % tab._points_label.text)
	var r: Dictionary = tab._rows["blades"]
	var lv0: int = st.get_skill("blades")
	_check((r["level"] as Label).text == "%d / 100" % lv0, "nível e teto (%s)" % (r["level"] as Label).text)
	_check((r["affects"] as Label).text.contains("espadas"), "o que a skill afeta")
	_check((r["mult"] as Label).text == load("res://scenes/ui/skill_ui.gd").fmt_mult(st.skill_mult("blades")), "multiplicador atual")
	_check(_focus() != null and tab.is_ancestor_of(_focus()), "foco entra na aba")
	(r["plus"] as Button).pressed.emit()
	await _wait(2)
	_check(st.get_skill("blades") == lv0 + 1 and st.skill_points == 3, "+ gasta 1 ponto em Lâminas")
	_check((r["level"] as Label).text == "%d / 100" % (lv0 + 1) and tab._points_label.text == "Pontos de skill: 3", "linha e topo atualizam")
	_check((r["mult"] as Label).text == load("res://scenes/ui/skill_ui.gd").fmt_mult(st.skill_mult("blades")), "multiplicador atualiza")
	# Teclado/gamepad: foco no + de Lâminas, ↓ = Armas Pesadas, A gasta.
	(r["plus"] as Button).grab_focus()
	await _wait(1)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(_focus() == tab._rows["heavy"]["plus"], "d-pad ↓ vai pro + de Armas Pesadas")
	_check(tab._detail_title.text == "Armas Pesadas", "foco mostra os detalhes da skill")
	var h0: int = st.get_skill("heavy")
	await _pad(JOY_BUTTON_A)
	_check(st.get_skill("heavy") == h0 + 1, "A gasta ponto em Armas Pesadas")
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	_check(st.get_skill("blades") == lv0 + 2 and st.skill_points == 1, "↑ + Enter gasta em Lâminas")
	(tab._rows["defense"]["plus"] as Button).pressed.emit()
	await _wait(2)
	_check(st.skill_points == 0, "pontos acabam")
	var d0: int = st.get_skill("defense")
	(tab._rows["defense"]["plus"] as Button).pressed.emit()
	await _wait(2)
	_check(st.get_skill("defense") == d0 and st.skill_points == 0, "sem pontos o + não gasta")
	# Arquétipo (perfis sintéticos).
	tab.archetypes_override = load("res://scenes/ui/skill_ui.gd").normalize_archetypes({
		"knight": {"name": "Cavaleiro", "description": "Lâmina e escudo.", "profile": {"blades": 3, "defense": 3, "heavy": 1}},
		"mage": {"name": "Mago", "description": "Magia elemental.", "profile": {"elemental": 4, "holy": 1}},
		"barbarian": {"name": "Bárbaro", "description": "Força bruta.", "profile": {"heavy": 4, "defense": 1}},
	})
	tab.refresh()
	await _wait(2)
	var a: Dictionary = tab.archetype_info()
	_check(String(a.get("id", "")) == "knight", "arquétipo pela distribuição = Cavaleiro (%s)" % a.get("id", ""))
	_check(tab._arch_name.text == "Cavaleiro", "nome do arquétipo na aba (%s)" % tab._arch_name.text)
	var body: String = tab._arch_body.get_parsed_text()
	# Com a API real do S (Stats.get_archetype), a descrição vem de data/archetypes.json.
	_check((body.contains("Lâmina e escudo.") or st.has_method("get_archetype")) and body.contains("Por quê:") and body.contains("Lâminas"), "descrição + por quê (top skills)")
	_check(body.contains("Também lembra:"), "mostra os parecidos")
	await _shot("skills_tab.png")

# --- HUD -----------------------------------------------------------------------

func _check_hud_seal() -> void:
	print("=== selo do HUD")
	var m := _menu()
	m.close()
	await _wait(2)
	paused = false
	var hud: Node = _main.get_node("HUD")
	var ps := _g("PerkSystem")
	var st := _stats()
	ps.points = 0
	ps.points_changed.emit(0)
	st.skill_points = 0
	st.emit_signal("skills_changed")
	await _wait(2)
	_check(not hud.talent_seal.visible, "sem pontos: sem selo")
	st.skill_points = 2
	st.emit_signal("skills_changed")
	await _wait(2)
	var badge: Node = hud.talent_seal.get_node_or_null("SkillCount")
	_check(hud.talent_seal.visible and badge != null and badge.visible and badge.get_node("Text").text == "2", "só pontos de skill: selo com a bolinha \"2\"")
	_check(hud.talent_hint.text == "Skills", "dica diz Skills")
	hud.talent_seal.pressed.emit()
	await _wait(3)
	_check(m.is_tab_open("skills"), "selo abre a aba Skills quando só há pontos de skill")
	m.close()
	await _wait(2)
	paused = false
	ps.points = 3
	ps.points_changed.emit(3)
	await _wait(2)
	_check(hud.talent_count.text == "3" and badge.visible and hud.talent_hint.text == "Pontos (P)", "talentos + skills: dois números")
	_check(String(hud.talent_seal.tooltip_text).contains("3 ponto(s) de talento") and String(hud.talent_seal.tooltip_text).contains("2 ponto(s) de skill"), "tooltip com os dois")
	hud.talent_seal.pressed.emit()
	await _wait(3)
	_check(m.is_tab_open("talents"), "com talentos pendentes o selo abre Talentos")
	m.close()
	await _wait(2)
	paused = false

# --- nada cortado em 1280×720 -----------------------------------------------------

## Controles visíveis fora da tela (ignora o que está dentro de
## ScrollContainer — ali rolar é o esperado — e o que é cortado de
## propósito com reticências).
func _offscreen(n: Node, view: Rect2, out: Array) -> void:
	for c in n.get_children():
		if not (c is Control) or not (c as Control).is_visible_in_tree():
			continue
		var r := (c as Control).get_global_rect()
		if not view.grow(1.0).encloses(r):
			out.append("%s %s" % [c.name, r])
		# v14 U: dentro de um quadro que corta (clip_contents, ex.: a árvore
		# com pan) sair da área é esperado, como num ScrollContainer.
		if not (c is ScrollContainer) and not (c as Control).clip_contents:
			_offscreen(c, view, out)

func _check_fit() -> void:
	print("=== 1280×720")
	var m := _menu()
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720))
	_check(root.get_visible_rect().size == view.size, "tela lógica 1280×720 (%s)" % root.get_visible_rect().size)
	for tab in ["talents", "skills"]:
		m.open_tab(tab)
		await _wait(4)
		var panel: Control = m._root.get_node("MarginContainer/Panel") if m._root.has_node("MarginContainer/Panel") else null
		if panel == null:
			for c in m._root.find_children("Panel", "PanelContainer", true, false):
				panel = c
				break
		_check(panel != null and panel.get_combined_minimum_size().x <= 1252 and panel.get_combined_minimum_size().y <= 692, "%s: tamanho mínimo cabe (%s)" % [tab, panel.get_combined_minimum_size() if panel else "?"])
		var out: Array = []
		_offscreen(m.get_page(tab), view, out)
		_check(out.is_empty(), "%s: nada fora da tela %s" % [tab, out.slice(0, 4)])
	m.close()
	await _wait(2)
	paused = false

func _screens() -> void:
	if _shots.is_empty():
		return
	var m := _menu()
	_stats().skill_points = 3
	_stats().emit_signal("skills_changed")
	m.open_tab("skills")
	await _wait(3)
	await _shot("skills.png")
	m.close()
	await _wait(2)
	paused = false
	await _shot("hud_seal.png")

# --- dados reais (se já existirem) -------------------------------------------

func _check_real_data() -> void:
	var m := _menu()
	var tab := _skills_tab()
	tab.archetypes_override = {}
	m.open_tab("skills")
	await _wait(3)
	var data: Dictionary = load("res://scenes/ui/skill_ui.gd").load_archetypes()
	_check(data.size() >= 16, "archetypes.json com perfis (%d)" % data.size())
	_check(not tab.archetype_info().is_empty() and tab._arch_name.text != "Aventureiro", "arquétipo exibido (%s)" % tab._arch_name.text)
	m.close()
	await _wait(2)
	paused = false

