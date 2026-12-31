extends "res://tools/check_build.gd"
## Ritmo de níveis (5.1) e garantia de lendário (5.3).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_progress.gd -- --save-path=<tmp>/

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	await _wait(3)
	_levels()
	await _legendaries()
	print("check_progress: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

## Abates de criaturas comuns do nível para subir, pelos dados reais.
func _levels() -> void:
	var mobs := _g("MobDB")
	var St: GDScript = load("res://scripts/combat/stats.gd")
	var before := 0.0
	for lv: int in [1, 3, 5, 8, 10, 15, 20, 30, 40, 50, 60, 70, 80, 90, 99]:
		var pay := []
		for id: String in mobs._mobs:
			var m: Dictionary = mobs.get_mob(id)
			if String(m.get("rank", "normal")) == "normal" and absf(float(m.get("level", 1)) - lv) <= maxf(3.0, lv * 0.3) and int(m.get("xp_reward", 0)) > 0:
				pay.append(roundf(float(m.xp_reward) * _curve(lv) / _curve(int(m.get("level", 1)))))
		pay.sort()
		var kills: float = St.xp_for_level(lv) / float(pay[pay.size() / 2])
		var goal := Vector2(9, 16) if lv <= 20 else Vector2(13, 28)
		_check(kills >= goal.x and kills <= goal.y, "nível %d: %.1f abates" % [lv, kills])
		print("  nível %d: %.1f abates" % [lv, kills])
		_check(St.xp_for_level(lv) > before, "nível %d custa mais que o anterior" % lv)
		before = St.xp_for_level(lv)

func _curve(lv: int) -> float:
	return 1.0 + 0.04 * (lv - 1) + 0.002 * (lv - 1) * (lv - 1)

## Mil chefes: nunca mais de oito seguidos sem lendário.
func _legendaries() -> void:
	var reg := _g("LegendaryRegistry")
	var wr := _g("WorldRegions")
	var region: Dictionary = wr.get_region("dg_cripta_gelo_boss")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_g("GameState").set_flag(reg.DRY_FLAG, 0)
	var dry := 0
	var worst := 0
	var got := 0
	var forced := 0
	for i in 1000:
		var sure: bool = reg.dry() >= reg.DRY_LIMIT
		var id: String = reg.roll_boss(region, "boss", 70, 70, rng)
		if id.is_empty():
			dry += 1
			_check(not sure, "a garantia falhou no sorteio %d" % i) if sure else null
		else:
			got += 1
			forced += int(sure)
			dry = 0
		worst = maxi(worst, dry)
	print("  1000 chefes: %d lendários, %d pela garantia, pior sequência %d" % [got, forced, worst])
	_check(worst <= 8, "nunca mais de oito chefes sem lendário (%d)" % worst)
	_check(forced > 0 and got > forced, "a sorte continua valendo (%d de %d pela garantia)" % [forced, got])
	_g("GameState").set_flag(reg.DRY_FLAG, 8)
	_check(reg.roll_boss(region, "boss", 40, 40, rng).is_empty() and reg.dry() == 8, "chefe abaixo do 60 não conta")
	_check(reg.roll_boss(region, "elite", 80, 80, rng).is_empty() and reg.dry() == 8, "elite não conta")
	_check("próximo chefe" in reg.promise(), "a garantia é dita ao jogador")
	var R: GDScript = load("res://scenes/ui/legendary_reveal.gd")
	_check(R.SECONDS <= 2.0, "revelação de até 2 s")
	R.show_item(self, String(_g("ItemDB").legendaries("snow")[0]), Vector2(300, 200))
	await create_timer(0.7).timeout
	_check(get_nodes_in_group("legendary_reveal").size() == 1 and not paused, "aparece sem parar o jogo")
	await _shot("lendario.png")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key)
	await create_timer(0.3).timeout
	_check(get_nodes_in_group("legendary_reveal").is_empty(), "uma tecla pula")
	R.show_item(self, String(_g("ItemDB").legendaries("snow")[0]), Vector2(300, 200))
	await create_timer(2.2).timeout
	_check(get_nodes_in_group("legendary_reveal").is_empty(), "some sozinha em até 2 s")
