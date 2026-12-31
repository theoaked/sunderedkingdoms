extends "res://tools/check_menu_v8.gd"
## Exercita os efeitos isolados, sem iniciar partida. --shots=<pasta> com renderização.

func _run() -> void:
	var vfx := _g("VFX")
	_main = Node2D.new()
	root.add_child(_main)
	current_scene = _main
	var start: int = vfx.active_count()
	var effects := []
	var anchors := []
	var bursts := ["hit_lightning", "hit_spark", "hit_crit", "mana_shield_hit",
		"fire_explosion", "fire_explosion_small", "meteor_explosion", "hit_fire",
		"ice_shatter", "ice_shatter_small", "frost_nova", "hit_ice",
		"heal_glow", "great_heal_glow", "heal_circle", "renew_burst"]
	var auras := ["mana_shield_aura", "divine_shield_aura", "guardian_aura", "renew_aura"]
	for id in bursts + auras:
		var index := anchors.size()
		var anchor := Node2D.new()
		_main.add_child(anchor)
		anchors.append(anchor)
		anchor.position = Vector2(160 + index % 4 * 320, 75 + floori(index / 4.0) * 140)
		var opts := {"dir": Vector2.RIGHT, "radius": 46.0, "duration": 0.7, "target": anchor}
		var fx: Node = vfx.spawn(id, anchor.position, opts)
		effects.append(fx)
		if id in bursts:
			_check(fx._burst != null and fx._life >= fx._burst.duration, id + " dura até a última partícula")
			_check(fx._burst._life.size() == int(vfx.get_effect(id).burst.count), id + " respeita a contagem")
		else:
			_check(fx == vfx.spawn(id, anchor.position, opts), id + " renova sem duplicar")
	var filings = effects[0]._burst
	_check(filings._life.size() == 39, "Primeiro impacto elétrico")
	var jump: Node = vfx.spawn("hit_lightning", Vector2(306, 75), {"chain_jump": true})
	effects.append(jump)
	_check(jump._burst._life.size() == 19, "Impacto de salto elétrico")
	var end := 0.0
	var valid := true
	for i in filings._life.size():
		var delay: float = filings._delay[i]
		var life: float = filings._life[i]
		valid = valid and delay >= 0 and delay <= 0.065 and life >= 0.39 and life <= 0.92
		end = maxf(end, delay + life)
	_check(valid and is_equal_approx(end, filings.duration), "Duração inclui a emissão escalonada")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
	if not _shots.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(_shots)
		_capture()
	await _wait(12)
	anchors[0].position.x += 32
	anchors[12].position.x += 32
	await _wait(2)
	_check(is_instance_valid(effects[0]) and effects[0].global_position.x == 160, "Limalha permanece no impacto")
	_check(effects[12].global_position == anchors[12].global_position, "Cura acompanha o alvo")
	await create_timer(3.0).timeout
	for fx in effects:
		_check(not is_instance_valid(fx), "Efeito temporário liberado")
	_main.queue_free()
	await _wait(3)
	_check(vfx.active_count() == start, "Contador de efeitos restaurado")
	print("check_impact_particles: %d ok, %d falhas" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _capture() -> void:
	for i in 60:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_shots.path_join("impactos_%02d.png" % i))
