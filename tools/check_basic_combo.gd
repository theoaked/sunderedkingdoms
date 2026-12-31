extends "res://tools/check_save_menu.gd"

func _run() -> void:
	if not _prepare():
		return
	change_scene_to_file("res://scenes/main.tscn")
	await _wait_frames()
	current_scene.get_node("ClassSelect")._on_chosen("knight")
	await _wait_frames(12)
	var p = current_scene.get_node("Player")
	var vis = p.get_node("Visual")
	var audio := root.get_node("GameAudio")
	audio.playback_enabled = true
	p.equipment.equip_direct("iron_sword")
	for basic in ["melee_strike", "punch", "arrow_basic", "wind_spark"]:
		if basic == "arrow_basic":
			p.equipment.equip_direct("short_bow")
		_check(p.spell_caster.set_primary(basic), basic + " selecionado")
		_check(p.spell_caster.get_primary() == basic, basic + " disponível")
		for step in [1, 2, 3, 4, 1]:
			p.stats.stamina = p.stats.max_stamina
			audio._last.erase("combo_finish")
			p._primary_attack()
			_check(vis._link == step and p._combo_step == step, "%s golpe %d" % [basic, step])
			p._primary_attack()
			_check(p._combo_step == step, "recarga não avança a sequência")
			var count := 0
			while (p._attack_cd > 0 or p.spell_caster.get_primary_cooldown() > 0) and count < 100:
				await physics_frame
				count += 1
			# A Faísca conjura antes de sair: o som acompanha o disparo.
			_check(audio._last.has("combo_finish") == (step == 4), "som exclusivo no quarto")
	await create_timer(.4).timeout
	p._primary_attack()
	_check(p._combo_step == 1, "pausa reinicia o combo")
	_check(p.dodge.start(), "esquiva iniciada")
	# Quadros de física: os de desenho variam com a carga do computador.
	for i in 6:
		await physics_frame
	_check(vis._echo_count > 0 and vis._rig.scale.y < vis.lpc_scale, "passo baixo com rastro")
	_check(p._combo_left == 0 and vis._link == 0, "esquiva corta o combo")
	for i in 36:
		await physics_frame
	_check(not p.stats.invulnerable and vis._rig.skew == 0.0 and vis._rig.scale == Vector2.ONE * vis.lpc_scale, "pose restaurada")
	print("check_basic_combo: %d falha(s)" % failures)
	quit(0 if failures == 0 else 1)
