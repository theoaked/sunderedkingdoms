extends "res://tools/check_build.gd"
## Música por intensidade (passo 5.6). Precisa de saída de áudio: rode sem
## --headless.
##
##   APPDATA=<tmp> godot --path . --script res://tools/check_music.gd -- --save-path=<tmp>/

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	var audio := _g("GameAudio")
	var m: Node = audio.music
	for id in ["forest", "plains", "desert", "snow", "crater", "dungeon", "city", "combat", "boss"]:
		var s := load(m.DIR % id) as AudioStreamOggVorbis
		_check(s != null and s.get_length() > 38.0, "faixa %s" % id)
	await _wait(5)
	_check(m.mood == "" and m._voices.is_empty(), "sem música no título")
	await _new_game("mage")
	P = _player()
	G = _g("Grid")
	S = P.stats
	paused = false
	S.invulnerable = true
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await create_timer(0.8).timeout
	_check(m.mood == "place" and m.wanted_track() in ["city", "forest"], "faixa do lugar (%s)" % m.wanted_track())
	_check(AudioServer.get_bus_index(&"Música") >= 0 and _g("GameOptions").volumes.has("music"), "volume próprio")
	var land: Dictionary = {}
	for map: String in _g("WorldManager").MAPS:
		var regions: Array = _g("WorldRegions").regions.filter(func(r: Dictionary) -> bool: return r.map == map)
		for r: Dictionary in regions:
			land[m.track_of(audio.environment(r))] = true
	_check(land.size() == 7 and not land.has(""), "sete faixas de lugar em uso (%s)" % [land.keys()])
	var place: String = m.place
	Engine.time_scale = 4.0
	await create_timer(4.0).timeout
	var c := Vector2i(31, 52)
	P.global_position = G.cell_to_world(c)
	P.grid_sync()
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await create_timer(1.0).timeout
	place = m.place
	var wolf: Node2D = load("res://scenes/enemies/enemy.tscn").instantiate()
	wolf.enemy_id = "wolf"
	wolf.position = G.cell_to_world(c + Vector2i(4, 0))
	_g("WorldManager").get_current_map().add_child(wolf)
	wolf.neutral = false
	wolf._engaged = true
	await create_timer(1.5).timeout
	_check(m.mood == "combat" and m._voices.combat.volume_linear > 0.9, "a luta sobe em um segundo (%.2f)" % m._voices.combat.volume_linear)
	_check(m._voices.has(place), "a do lugar espera")
	wolf.rank = "boss"
	await create_timer(0.8).timeout
	_check(m.mood == "boss" and m._voices.has("boss") and m._voices.has("combat"), "chefe troca com sobreposição")
	wolf.queue_free()
	await create_timer(3.0).timeout
	_check(m.mood == "boss", "não some no mesmo instante")
	await create_timer(3.0).timeout
	_check(m.mood == "place", "acalma depois da luta")
	await create_timer(4.6).timeout
	_check(not m._voices.has("boss") and not m._voices.has("combat") and m._voices[place].volume_linear > 0.9, "a música baixa e a do lugar volta")
	var peak := 0.0
	var bus := AudioServer.get_bus_index(&"Música")
	for i in 20:
		await process_frame
		peak = maxf(peak, db_to_linear(AudioServer.get_bus_peak_volume_left_db(bus, 0)))
	_check(peak > 0.0005 and peak < 0.6, "sai som pelo canal (%f)" % peak)
	m._voices[place].set_meta("age", 1000.0)
	await create_timer(3.0).timeout
	_check(m.wanted_track() == "" and m._rest > 0.0, "descansa depois de duas voltas")
	Engine.time_scale = 1.0
	_g("GameOptions").volumes.music = 0
	_g("GameOptions").changed.emit()
	_check(AudioServer.is_bus_mute(bus), "zero cala só a música")
	audio.stop_all()
	_main.queue_free()
	await _wait(6)
	print("check_music: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)
