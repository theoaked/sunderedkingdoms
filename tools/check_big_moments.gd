extends "res://tools/check_menu_v8.gd"
## Checagem dos momentos grandes (scripts/vfx/big_moment.gd): personagem, luz e
## chão guardam a marca, sem mudar regra nenhuma.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_big_moments.gd -- --save-path=<tmp>/ [--shots=<pasta>]
##
## Com --shots e janela, grava cada momento do jeito antigo e com a regra.

const FIELD := Vector2(31 * 32 + 16, 52 * 32 + 16)
var _rule: Script

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_rule = load("res://scripts/vfx/big_moment.gd")
	await _new_game("mage")
	var map_id := "overworld"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map_id = a.substr(6)
	_g("WorldManager").load_map_now(map_id)
	await _wait(8)
	paused = false
	_g("GameClock").set_hour(12.0) if _g("GameClock").has_method("set_hour") else null
	if map_id == "overworld":
		await _go(FIELD)
	if _shots.is_empty():
		_check_data()
		await _check_mark()
		await _check_subject()
		await _check_off()
		await _check_limits()
	else:
		await _take_shots()
	_g("GameAudio").stop_all()
	_main.queue_free()
	await _wait(4)
	print("check_big_moments: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _go(at: Vector2) -> void:
	var p := _player()
	p.get("_mover").teleport(at)
	await _wait(6)
	for n in get_nodes_in_group("enemy_spawner") + get_nodes_in_group("enemy"):
		if n.global_position.distance_to(at) < 1200:
			n.queue_free()
	await _wait(3)

func _marks() -> Array:
	return get_nodes_in_group("ground_mark").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())

func _clear() -> void:
	for n in get_nodes_in_group("ground_mark") + get_nodes_in_group("corpse") + get_nodes_in_group("enemy"):
		n.queue_free()
	_rule._recent.clear()
	_g("VFX").moment_light().clear()
	await _wait(2)

func _mob(offset: Vector2, id := "wolf", hp := 100000) -> Node2D:
	var e: Node2D = load("res://scenes/enemies/enemy.tscn").instantiate()
	e.set("enemy_id", id)
	var map: Node2D = _g("WorldManager").get_current_map()
	e.position = map.to_local(_player().global_position + offset)
	map.add_child(e)
	await _wait(3)
	e.set_physics_process(false)
	e.get_node("Stats").max_hp = hp
	e.get_node("Stats").hp = hp
	return e

func _seconds(t: float) -> void:
	await create_timer(t).timeout

func _check_data() -> void:
	var vfx := _g("VFX")
	var Mark: Script = load("res://scripts/vfx/ground_mark.gd")
	var bad: Array = []
	for id: String in vfx.effect_ids():
		var spec: Dictionary = vfx.get_effect(id).get("moment", {})
		if spec.is_empty():
			continue
		for key in ["light", "strength", "mark", "life"]:
			if not spec.has(key):
				bad.append("%s sem %s" % [id, key])
		if spec.has("scar") and not _rule.SCARS.has(spec.scar) or not Mark.KINDS.has(spec.mark):
			bad.append(id + " usa marca desconhecida")
		for old: String in spec.get("replaces", []):
			if not vfx.has_effect(old):
				bad.append("%s troca %s, que não existe" % [id, old])
	_check(bad.is_empty(), "todo momento marca personagem, luz e chão %s" % [bad])
	for theme: String in _rule.ZONES:
		if not Mark.KINDS.has(_rule.ZONES[theme].mark) or not _rule.SCARS.has(_rule.ZONES[theme].get("scar", "char")):
			bad.append(theme)
	_check(bad.is_empty(), "temas de zona com marca conhecida %s" % [bad])
	_check(Mark.SURFACES.all(func(s: String) -> bool: return Mark.COLORS[s].size() == 4), "cores para os nove pisos")

func _check_mark() -> void:
	var vfx := _g("VFX")
	var at: Vector2 = _player().global_position + Vector2(120, 0)
	vfx.spawn("meteor_explosion", at, {"radius": 70})
	_check(_marks().size() == 1 and _marks()[0].radius == 70, "o meteoro deixa uma marca do tamanho dele")
	_check(vfx.moment_light().active() == 2, "um clarão e a luz das brasas")
	vfx.spawn("meteor_explosion", at, {"radius": 70})
	_check(_marks().size() == 1, "repetir no mesmo lugar não empilha")
	await _seconds(4.7)
	_check(vfx.moment_light().active() == 1, "as brasas ainda iluminam")
	await _seconds(3.8)
	_check(vfx.moment_light().active() == 0 and not vfx.moment_light().visible, "a luz passa")
	_check(_marks().size() == 1, "a marca fica")
	await _clear()

func _check_subject() -> void:
	var vfx := _g("VFX")
	var near := await _mob(Vector2(96, 0))
	var far := await _mob(Vector2(-200, 0))
	var cell: Vector2 = near.global_position
	var at: Vector2 = near.global_position - Vector2(20, 0)
	vfx.spawn("meteor_explosion", at, {"radius": 70})
	await _wait(5)
	var visual: CanvasItem = near.get_node("Visual")
	_check(visual.modulate.r < 0.8 and far.get_node("Visual").modulate.r > 0.95, "só quem estava no raio fica chamuscado (%.2f)" % visual.modulate.r)
	_check(near.global_position == cell, "o corpo não sai do lugar na grade")
	await _seconds(2.6)
	_check(visual.modulate.is_equal_approx(Color.WHITE), "a cor volta (%s)" % visual.modulate)
	_rule._recent.clear()
	near.get_node("Stats").hp = 1
	vfx.spawn("meteor_explosion", at, {"radius": 70})
	near.get_node("Stats").take_damage(50, _player())
	await _seconds(2.2)
	var bodies := get_nodes_in_group("corpse")
	_check(bodies.size() == 1 and bodies[0]._scar == "char", "quem morre ali vira um corpo queimado")
	far.get_node("Stats").hp = 1
	far.get_node("Stats").take_damage(50, _player())
	await _seconds(2.2)
	bodies = get_nodes_in_group("corpse").filter(func(c: Node) -> bool: return c._scar.is_empty())
	_check(bodies.size() == 1, "longe, o corpo é o de sempre")
	await _clear()

func _check_off() -> void:
	_rule.enabled = false
	_g("VFX").spawn("ground_slam", _player().global_position + Vector2(90, 0), {"radius": 72})
	await _wait(3)
	_check(_marks().is_empty() and _g("VFX").moment_light().active() == 0, "desligada, a regra não faz nada")
	_rule.enabled = true
	await _clear()

func _check_limits() -> void:
	var vfx := _g("VFX")
	for i in 22:
		vfx.spawn("ground_slam", _player().global_position + Vector2(i % 6 * 70 - 200, i / 6 * 70 - 120), {"radius": 60})
	await _wait(3)
	_check(_marks().size() <= 16, "no máximo 16 marcas (%d)" % _marks().size())
	await _clear()

# --- capturas -------------------------------------------------------------------

func _snap(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_shots.path_join(file))

func _take_shots() -> void:
	var places := {"campo": FIELD}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			if a == "--at=here":
				places = {"aqui": _player().global_position}
				continue
			var xy := a.substr(5).split(",")
			places = {xy[2]: Vector2(float(xy[0]) * 32 + 16, float(xy[1]) * 32 + 16)}
		if a.begins_with("--hour="):
			_g("GameClock").set_hour(float(a.substr(7)))
	if "--extras" in OS.get_cmdline_user_args():
		await _extra_shots()
		return
	for place: String in places:
		await _go(places[place])
		for id: String in ["meteor", "ground_slam", "boss_death"]:
			for on: bool in [false, true]:
				_rule.enabled = on
				await _clear()
				var near := await _mob(Vector2(110, 10))
				var weak := await _mob(Vector2(150, -30), "wolf", 1)
				await _wait(10)
				var at: Vector2 = _player().global_position + Vector2(128, -4)
				var name := "%s_%s_%s" % [place, id, "depois" if on else "antes"]
				_g("VFX").spawn(id, at, {"radius": 72, "debris": Color(0.6, 0.55, 0.5)})
				if id == "meteor":
					await _seconds(0.37)
				weak.get_node("Stats").take_damage(50, _player())
				near.get_node("Stats").take_damage(50, _player())
				await _seconds(0.09)
				await _snap(name + "_1.png")
				await _seconds(0.35)
				await _snap(name + "_2.png")
				await _seconds(2.6)
				await _snap(name + "_3.png")
	_rule.enabled = true

## Os outros momentos, só com a regra ligada.
func _extra_shots() -> void:
	for id: String in ["frost_nova", "holy_hammer", "heavy_blow", "sea_of_flames", "corruption_pool", "static_storm", "raging_ground"]:
		await _clear()
		var weak := await _mob(Vector2(150, -20), "wolf", 1)
		await _wait(8)
		var at: Vector2 = _player().global_position + Vector2(128, -4)
		if _g("VFX").has_effect(id):
			_g("VFX").spawn(id, at)
		else:
			var spell: Dictionary = _g("SpellDB").get_spell(id).duplicate()
			spell["at_aim"] = true
			load("res://scripts/abilities/ground_zone.gd").cast(_player(), spell, _player().get_node("Stats"), Vector2.RIGHT, at)
		if is_instance_valid(weak) and not weak.get_node("Stats").is_dead:
			weak.get_node("Stats").take_damage(50, _player())
		await _seconds(0.1)
		await _snap(id + "_1.png")
		await _seconds(2.0)
		for n in get_nodes_in_group("ground_zone"):
			n.queue_free()
		await _seconds(0.3)
		await _snap(id + "_2.png")
