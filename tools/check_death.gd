extends "res://tools/check_menu_v8.gd"
## Tela de morte: golpes guardados, resumo, destino do renascimento, pausa,
## foco, teclas bloqueadas, masmorra, carregar por cima e troca de mapa em
## andamento.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_death.gd -- --save-path=<tmp>/

var _died := 0

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_death: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	UIPauseS = load("res://scenes/ui/ui_pause.gd")
	await _new_game("knight")
	_unpause()
	_g("EventBus").player_died.connect(func(): _died += 1)
	_check_destinations()
	await _check_summary()
	await _check_screen_input()
	await _check_button()
	await _check_dungeon()
	await _check_mid_change()
	await _check_load_over()
	await _check_main_freed()
	_g("SaveSystem").delete_save()
	print("check_death: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(1 if _fails.size() else 0)

func _screen() -> Node:
	return get_first_node_in_group("death_screen")

func _stats() -> Node:
	return _player().get_node("Stats")

func _cell() -> Vector2i:
	return _g("Grid").cell_of(_player())

func _kill(source: Node = null) -> void:
	_stats().invulnerable = false
	_stats().take_damage(9999999, source)

func _dist(a: Vector2i, b: Vector2i) -> int:
	return _g("Grid").cell_distance(a, b)

func _check_destinations() -> void:
	var respawn: Script = load("res://scripts/world/respawn.gd")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	var fog := _g("MapFog")
	var home: Dictionary = respawn.nearest("overworld", Vector2i(300, 300))
	_check(home.id == "bastiao", "sem outro lugar conhecido, renasce no Bastião (%s)" % home.id)
	var saved: Dictionary = fog.serialize()
	for s: Dictionary in layout.settlements:
		fog.reveal("overworld", Vector2i(s.cell[0], s.cell[1]))
	var count := 0
	for s: Dictionary in layout.settlements:
		var cell := Vector2i(s.cell[0], s.cell[1])
		var got: Dictionary = respawn.nearest("overworld", cell)
		if s.type == "ruin":
			_check(got.id != s.id, "ruína %s não recebe ninguém" % s.name)
			continue
		count += 1
		_check(got.id == s.id, "caindo em %s renasce lá (%s)" % [s.name, got.id])
		var safe: Dictionary = load("res://scripts/world/geography.gd").safe_cell(cell, _player())
		_check(_dist(safe.cell, cell) <= 40 and _g("Grid").can_enter(safe.cell, _player()), "%s: chegada andável perto do centro (%s)" % [s.name, safe.cell])
	_check(count >= 20, "%d assentamentos aceitam o renascimento" % count)
	for d: Dictionary in layout.dungeons:
		_check(respawn.world_cell(d.map_id, Vector2i.ZERO) == Vector2i(d.cell[0], d.cell[1]), "%s usa a entrada no mundo" % d.name)
	fog.deserialize(saved)


func _check_summary() -> void:
	var world := _g("WorldManager")
	var st := _stats()
	st.invulnerable = false
	# Um inimigo de verdade, tirado da cena base e parado.
	var wolf: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	wolf.enemy_id = "wolf"
	_main.add_child(wolf)
	wolf.global_position = _player().global_position + Vector2(64, 0)
	wolf.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(1)
	st.xp = 0
	world.start_life()
	st.add_xp(30)
	_g("EventBus").enemy_killed.emit(null, 0)
	_g("EventBus").enemy_killed.emit(null, 0)
	world.play_time += 125.0
	for i in 6:
		st.hp = st.max_hp
		st.take_damage(10 + i, wolf)
	var hits: Array = _screen().hits
	_check(hits.size() == 5, "guarda os 5 últimos golpes (%d)" % hits.size())
	_check(hits.back().who == _g("MobDB").get_mob("wolf").name and hits.back().level == wolf.level and hits.back().attack == "Golpe corpo a corpo", "quem e como (%s)" % hits.back())
	var before: int = st.hp
	st.take_damage(20, null)
	_check(hits.back().amount == before - st.hp and hits.back().who == "", "valor é a vida perdida de fato (%d)" % hits.back().amount)
	_died = 0
	before = st.hp
	_kill(wolf)
	_check(_died == 1, "player_died sai uma vez")
	var s: Dictionary = _screen().summary
	_check(_screen().is_open() and paused and _holds(_screen()), "a tela abre e pausa o jogo")
	_check(s.killer.who == hits.back().who and hits.back().amount == before, "quem matou: %s, %d" % [s.killer.get("who"), hits.back().amount])
	_check(s.xp == 30 and s.kills == 2 and absf(s.alive - 125.0) < 3.0, "XP, abates e tempo desde o renascimento (%s)" % s)
	_check(not String(s.place).is_empty() and "dia 1" in s.time, "lugar e hora (%s, %s)" % [s.place, s.time])
	_check(st.is_dead and st.hp == 0, "continua caído enquanto a tela está aberta")
	_check(_player().get_node("Visual")._dead, "o corpo cai")
	st.take_damage(50, wolf)
	_check(_died == 1, "caído não morre de novo")
	st.add_timed_modifier({"damage_pct": 0.2}, 60.0)
	st.add_timed_modifier({"move_speed_pct": -0.5}, 60.0)
	_check(_screen().revive(), "revive() renasce")
	_check(not _screen().is_open() and not paused, "tela fechada e jogo solto")
	_check(st.hp == st.max_hp and st.mana == st.max_mana and st.stamina == st.max_stamina and not st.is_dead, "barras cheias")
	_check(st.get_timed_modifiers().size() == 1, "efeito ruim some, bônus fica (%s)" % [st.get_timed_modifiers()])
	_check(_dist(_cell(), Vector2i.ZERO) <= 40 and _g("Grid").occupant(_cell()) in [null, _player()], "de volta ao Bastião (%s)" % _cell())
	_check(not _player().get_node("Visual")._dead, "de pé")
	_check(world.life.kills == 0 and world.life.xp == st.total_xp(), "a jornada recomeça")
	_check(not _screen().revive(), "revive() fora da tela não faz nada")
	wolf.queue_free()
	await _wait(2)

func _check_screen_input() -> void:
	_kill()
	await create_timer(0.5).timeout
	_check(not _screen().button.has_focus() and _screen().button.disabled, "nada confirma durante a queda")
	await create_timer(1.4).timeout
	_check(_screen().button.has_focus(), "foco no botão")
	_check(_screen().button.text.begins_with("Reviver em "), "o botão diz o lugar (%s)" % _screen().button.text)
	var slot: Dictionary = _g("SaveSystem").read_slot(1)
	for key in [KEY_ESCAPE, KEY_F5, KEY_F9, KEY_I, KEY_M, KEY_P]:
		await _key(key)
		_check(_screen().is_open() and _stats().hp == 0, "tecla %s não fecha a tela" % OS.get_keycode_string(key))
	_check(_g("SaveSystem").read_slot(1) == slot, "F5 não salva com o jogador caído")
	_check(not _menu().visible, "nenhum menu abre por cima")
	await _pad(JOY_BUTTON_B)
	_check(_screen().is_open(), "B não fecha a tela")

func _check_button() -> void:
	await _key(KEY_ENTER)
	await create_timer(1.5).timeout
	_check(not _screen().is_open() and not paused and _stats().hp == _stats().max_hp, "Enter no botão renasce")
	_check(not _g("WorldManager").is_changing(), "o escurecimento termina")
	_kill()
	await create_timer(1.9).timeout
	await _pad(JOY_BUTTON_A)
	await create_timer(1.5).timeout
	_check(not _screen().is_open() and not _stats().is_dead, "A do controle renasce")

func _check_dungeon() -> void:
	var world := _g("WorldManager")
	world.load_map_now("crypt")
	await _wait(4)
	_kill()
	var s: Dictionary = _screen().summary
	_check(s.place == String(world.get_current_map().display_name), "lugar é a masmorra (%s)" % s.place)
	_check(s.dest.id == "bastiao", "da Cripta volta ao Bastião")
	await create_timer(0.8).timeout
	_check(world.current_map_id == "crypt", "não sai da masmorra antes da escolha")
	_screen().revive()
	await _wait(3)
	_check(world.current_map_id == "overworld" and _dist(_cell(), Vector2i.ZERO) <= 40, "renasce no mundo aberto (%s)" % _cell())
	# Entrada longe do Bastião, com uma vila conhecida ao lado.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_layout.json"))
	var d: Dictionary = layout.dungeons.back()
	var respawn: Script = load("res://scripts/world/respawn.gd")
	var saved: Dictionary = _g("MapFog").serialize()
	for t: Dictionary in layout.settlements:
		_g("MapFog").reveal("overworld", Vector2i(t.cell[0], t.cell[1]))
	var want: Dictionary = respawn.nearest("overworld", Vector2i(d.cell[0], d.cell[1]))
	world.load_map_now(d.map_id)
	await _wait(4)
	_kill()
	_check(_screen().summary.dest.id == want.id, "%s: destino é %s" % [d.name, want.name])
	_screen().revive()
	await _wait(3)
	_check(_dist(_cell(), want.cell) <= 40, "chegou a %s (%s)" % [want.name, _cell()])
	_g("MapFog").deserialize(saved)

func _check_mid_change() -> void:
	var world := _g("WorldManager")
	world.change_map("crypt")
	await _wait(2)
	_kill()
	await create_timer(1.2).timeout
	_check(world.current_map_id == "overworld" and _screen().is_open(), "morrer no escurecimento cancela a troca de mapa")
	_check(not world.is_changing(), "e a tela clareia")
	_screen().revive()
	await _wait(2)
	_check(not paused and world.current_map_id == "overworld", "renasce normalmente")

func _check_load_over() -> void:
	var saves := _g("SaveSystem")
	var world := _g("WorldManager")
	world.life.kills = 7
	_check(saves.save_game(), "salva vivo")
	world.life.kills = 0
	_kill()
	await _wait(2)
	_check(saves.load_game(), "carrega com a tela aberta")
	await _wait(3)
	_check(not _screen().is_open() and not _holds(_screen()) and not _stats().is_dead, "a tela fecha e solta a pausa")
	_check(not _player().get_node("Visual")._dead, "de pé depois de carregar")
	_check(world.life.kills == 7, "a jornada vem do save")
	paused = false
	var old: Dictionary = saves.read_slot(1)
	old.world.erase("life")
	_check(saves.restore_game(old, 1), "save sem jornada carrega")
	await _wait(2)
	_check(int(world.life.xp) == _stats().total_xp(), "e conta a partir de agora")

## Voltar ao menu inicial libera a cena com a tela aberta.
func _check_main_freed() -> void:
	paused = false
	_kill()
	await _wait(2)
	_check(paused, "pausado na tela")
	_main.queue_free()
	await _wait(3)
	_check(not paused, "sair para o menu não deixa o jogo travado")
