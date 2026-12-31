extends "res://tools/check_save_menu.gd"

func _layers(audio: Node) -> Array:
	var layers := []
	for voice in audio._spatial:
		if voice.playing and voice.stream.resource_path.get_file().begins_with("impact_"):
			var id: String = voice.stream.resource_path.get_file().get_basename().trim_prefix("impact_")
			id = id.get_slice("_v", 0)
			# As camadas de peso e de golpe final são conferidas à parte.
			if id not in ["weight", "crit", "kill"]:
				layers.append(id)
	layers.sort()
	return layers

func _skeleton_mix(audio: Node, player: Node2D) -> void:
	var enemy = load("res://scenes/enemies/enemy.tscn").instantiate()
	enemy.enemy_id = "skeleton"
	enemy.position = player.global_position + Vector2(32, 0)
	current_scene.add_child(enemy)
	enemy.set_physics_process(false)
	enemy._mover.sync()
	player._set_lock_target(enemy)
	audio.stop_all()
	audio.playback_enabled = true
	audio._last.clear()
	# Meça o impacto separado, mantendo sua contribuição na mixagem de efeitos.
	var bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, "ImpactTest")
	AudioServer.set_bus_send(bus, audio.BUSES.effects)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1
	AudioServer.add_bus_effect(bus, capture)
	var mix := AudioEffectCapture.new()
	mix.buffer_length = 1
	var effects := AudioServer.get_bus_index(audio.BUSES.effects)
	AudioServer.add_bus_effect(effects, mix)
	player._try_attack()
	_check(_layers(audio).has("bone"), "ataque normal acerta o esqueleto")
	for voice in audio._spatial:
		if voice.playing and voice.stream in audio.takes("impact_bone"):
			voice.bus = "ImpactTest"
	var stop := Time.get_ticks_msec() + 480
	while Time.get_ticks_msec() < stop:
		OS.delay_msec(4)
		await process_frame
	var bone_energy := _energy(capture)
	var total := _energy(mix)
	print("Energia dos ossos / efeitos: ", bone_energy, " / ", total)
	_check(bone_energy > .1 and bone_energy > total * .15, "ossos audíveis junto ao golpe")
	for voice in audio._spatial:
		voice.bus = audio.BUSES.effects
	AudioServer.remove_bus_effect(effects, AudioServer.get_bus_effect_count(effects) - 1)
	AudioServer.remove_bus(bus)

func _energy(capture: AudioEffectCapture) -> float:
	var energy := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		energy += frame.length_squared()
	return energy

func _playing(audio: Node, id: String) -> bool:
	return audio._spatial.any(func(v): return v.playing and v.stream in audio.takes(id))

## Peso, crítico e golpe final soam só quando devem.
func _accents(audio: Node, player: Node2D) -> void:
	for case in [["sword", false, 2, []], ["warhammer", false, 2, ["weight"]], ["sword", true, 2, ["crit"]], ["sword", false, 100000, ["kill"]]]:
		var enemy = load("res://scenes/enemies/enemy.tscn").instantiate()
		enemy.enemy_id = "orc"
		enemy.position = player.global_position + Vector2(36, 0)
		current_scene.add_child(enemy)
		audio.stop_all()
		audio.playback_enabled = true
		audio._last.clear()
		audio._weight_until = 0
		player.get_node("Stats").last_hit_crit = case[1]
		load("res://scripts/combat/item_effects.gd").deal_hit(player, enemy, case[2], {"impact": case[0]})
		for id in ["weight", "crit", "kill"]:
			_check(_playing(audio, "impact_" + id) == (id in case[3]), "camada %s em %s" % [id, case])
		if is_instance_valid(enemy):
			enemy.queue_free()
		await process_frame
	player.get_node("Stats").last_hit_crit = false

func _run() -> void:
	if not _prepare():
		return
	var audio := root.get_node("GameAudio")
	var voice = load("res://scripts/enemies/enemy_voice.gd")
	var mobs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mobs.json"))
	var clips := {}
	for id in mobs:
		clips[voice.new(id, false).impact_material()] = true
	for id in audio._casts.keys() + ["sword", "spear", "mace", "axe", "fist"]:
		clips[audio._impact_attack(id)] = true
	for id in clips:
		var clip: AudioStreamWAV = audio._clip("impact_" + id)
		_check(clip and not clip.stereo and clip.get_length() >= .1, "impact_" + id)
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames(12)
	var player := current_scene.get_node("Player") as Node2D
	await _skeleton_mix(audio, player)
	var effects = load("res://scripts/combat/item_effects.gd")
	for pair in [["skeleton", "sword", "bone", "blade"], ["slime", "sword", "slime", "blade"],
			["slime", "fire_bolt", "slime", "fire"], ["orc", "arrow_basic", "armor", "arrow"]]:
		var enemy = load("res://scenes/enemies/enemy.tscn").instantiate()
		enemy.enemy_id = pair[0]
		enemy.position = player.global_position + Vector2(36, 0)
		current_scene.add_child(enemy)
		audio.stop_all()
		audio.playback_enabled = true
		audio._last.erase("impact")
		enemy.stats.invulnerable = true
		enemy.stats.take_damage(2, player, false, "fist")
		enemy.stats.invulnerable = false
		enemy.stats.set_barrier("test", 10, 1.0)
		enemy.stats.take_damage(2, player, false, "fist")
		enemy.stats.clear_barriers()
		_check(not audio._last.has("impact"), "esquiva e absorção sem impacto")
		if pair[0] == "skeleton":
			for i in audio._spatial.size():
				audio._play_at("swing", player.global_position, -10.0, 1.0)
			_check(audio._spatial.all(func(v): return v.playing), "fontes ocupadas antes do golpe")
		effects.deal_hit(player, enemy, 100000, {"impact": pair[1]})
		var expected: Array = pair.slice(2)
		expected.sort()
		_check(enemy.stats.is_dead and _layers(audio) == expected, str(pair) + " " + str(_layers(audio)))
	await _accents(audio, player)
	print("check_impacts: %d sons, %d falha(s)" % [clips.size(), failures])
	quit(0 if failures == 0 else 1)
