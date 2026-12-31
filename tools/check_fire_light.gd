extends "res://tools/check_ground.gd"
## O fogo ilumina até apagar de vez, e o efeito de quem conjura anda com ele.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_fire_light.gd -- --save-path=<tmp>/ [--shots=<pasta>]

var V: Node

func _ice() -> void:
	V = _g("VFX")
	S.max_mana = 5000
	S.mana_regen_per_sec = 500.0
	await _follow()
	await _flame()
	await _zone()
	await _ember_seal()
	await _burning_mob()
	await _boss_floor()
	await _crowd()

func _shock() -> void: pass
func _vapor() -> void: pass
func _cloud() -> void: pass
func _bush_areas() -> void: pass
func _water() -> void: pass

func _lights() -> Array:
	return V.moment_light()._lights.filter(func(l: Dictionary) -> bool: return l.lasting)

func _marks() -> Array:
	return get_nodes_in_group("ground_mark").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())

func _reset() -> void:
	for n in _marks():
		n.queue_free()
	V.moment_light().clear()
	V.BigMoment._recent.clear()
	await _wipe()

func _effects() -> Array:
	return get_nodes_in_group("vfx").filter(func(n: Node) -> bool: return n is Node2D and "effect_id" in n and not n.is_queued_for_deletion())

## Toda magia: o que envolve quem conjura continua em volta depois de um passo.
func _follow() -> void:
	var DB := _g("SpellDB")
	var home: Vector2 = P.global_position
	var left := []
	var seen := {}
	# A grade puxaria o jogador de volta no meio da medição.
	P.process_mode = Node.PROCESS_MODE_DISABLED
	for id: String in DB.all_ids():
		var spell: Dictionary = DB.get_spell(id)
		var cast: String = V.spell_vfx(spell, "cast")
		var style: String = V.Release.style_for(id, spell)
		if seen.has(cast + style):
			continue
		seen[cast + style] = true
		for n in _effects():
			n.free()
		V.release(id, spell, P, Vector2.RIGHT)
		V.spawn(cast, P.global_position, {"dir": Vector2.RIGHT, "target": P})
		var born := _effects().map(func(n: Node) -> Array: return [n, n.global_position - P.global_position])
		P.global_position = home + Vector2(48, 0)
		await process_frame
		await process_frame
		for b: Array in born:
			if not is_instance_valid(b[0]) or b[0].effect_id == "dash_dust" or "style" in b[0] and b[0].style == "rift":
				continue
			var bits: Array = b[0].get_children().filter(func(c: Node) -> bool: return c is CPUParticles2D and not c.local_coords)
			if b[0].global_position.distance_to(P.global_position + b[1]) > 1.0 or not bits.is_empty():
				left.append("%s: %s" % [id, b[0].effect_id])
		P.global_position = home
	_check(seen.size() > 30 and left.is_empty(), "%d efeitos de conjuração andam com quem lança %s" % [seen.size(), left])
	# De verdade: a Seta de Fogo lançada correndo.
	for n in _effects():
		n.free()
	P.get_node("SpellCaster")._cast_spell("fire_bolt")
	for i in 8:
		P.global_position += Vector2(2.3, 0)
		await process_frame
	await _shot("seta_correndo.png")
	var around := _effects().filter(func(n: Node) -> bool: return n.effect_id in ["fire_cast", "fire_sigil", "release_fire_bolt"])
	_check(around.size() == 3 and around.all(func(n: Node) -> bool: return n.global_position.distance_to(P.global_position) < 14.0), "o fogo da Seta envolve quem corre (%d)" % around.size())
	P.global_position = home
	P.process_mode = Node.PROCESS_MODE_INHERIT
	await _reset()

func _flame() -> void:
	var map: Node2D = _g("WorldManager").get_current_map()
	T._flames(map, P, _at(4), 1.0, 3.0, true)
	await _wait(2)
	_check(_marks().size() == 1 and _lights().size() == 1, "a chama do chão marca e ilumina")
	var mark: Node2D = _marks()[0]
	await create_timer(1.0).timeout
	await _shot("chama_1s.png")
	await create_timer(1.7).timeout
	_check(is_equal_approx(mark.glow(), 1.0), "luz inteira enquanto a chama arde (%.2f)" % mark.glow())
	await create_timer(1.0).timeout
	_check(_flames().is_empty() and mark.glow() > 0.3 and mark.glow() < 1.0, "depois ela cai com as brasas (%.2f)" % mark.glow())
	await _shot("brasas.png")
	var heat: float = mark.material.get_shader_parameter("heat_time")
	mark._age = heat * 1.15 - 0.15
	_check(mark.glow() > 0.0 and mark.get("_lamp") != null, "ainda há luz com a última brasa")
	mark._age = heat * 1.15
	await _wait(3)
	_check(_lights().is_empty() and is_instance_valid(mark), "e ela some quando a brasa apaga; a mancha escura fica")
	await _reset()
	T._flames(map, P, _at(4), 1.0, 6.0)
	await create_timer(1.0).timeout
	await _shot("arbusto_1s.png")
	await _reset()

func _zone() -> void:
	S.add_timed_modifier({"zone_duration_pct": 0.75}, 60.0)
	await _cast("sea_of_flames", _at(5))
	S._timed_mods.clear()
	var z: Node2D = get_nodes_in_group("ground_zone").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())[0]
	var mark: Node2D = _marks()[0]
	_check(_lights().size() == 1 and _lights()[0].radius >= z._base * 1.35, "a luz cobre o fogo que se espalha (%.0f px)" % _lights()[0].radius)
	_check(z.left > 10.0 and mark._embers > z.left and mark.life > z.left, "zona longa: as brasas passam dela (%.1f s de %.1f s)" % [z.left, mark._embers])
	z.age += z.left - 0.3
	mark._age += z.left - 0.3
	z._next = 99.0
	z.left = 0.3
	await _wait(2)
	_check(is_equal_approx(mark.glow(), 1.0), "o Mar de Chamas ilumina até o fim (%.2f)" % mark.glow())
	await _reset()

func _ember_seal() -> void:
	await _cast("ember_seal", _at(4))
	_check(_lights().size() == 1, "o Selo de Brasas ilumina")
	var t := 0
	while not _lights().is_empty() and t < 600:
		await physics_frame
		t += 1
	var seals := P.get_parent().get_children().filter(func(n: Node) -> bool: return n.get_script() == load("res://scripts/abilities/sigil.gd"))
	_check(t > 60 and t < 600 and seals.is_empty(), "e a luz sai com ele (%d quadros)" % t)
	await _reset()

func _burning_mob() -> void:
	_g("GameClock").set_hour(23.0)
	var e := await _target(4)
	e.set_physics_process(false)
	T.apply(e, "burning", 2.0, 1.0)
	await _wait(20)
	var aura: Node = e.get_node_or_null("VFXAura_burn_fire")
	_check(aura != null and aura._lamp.color.r > 0.3, "quem queima ilumina à noite")
	await _shot("queimando_noite.png")
	var gone := 0
	while is_instance_valid(aura) and gone < 400:
		if aura._ending and aura.modulate.a > 0.2 and aura._lamp.color.r <= 0.0:
			break
		await physics_frame
		gone += 1
	_check(not is_instance_valid(aura), "até a chama sumir")
	var map: Node2D = _g("WorldManager").get_current_map()
	T._flames(map, P, _at(4), 1.0, 6.0)
	await create_timer(1.0).timeout
	await _shot("chama_noite.png")
	_g("GameClock").set_hour(10.0)
	e.queue_free()
	await _reset()

func _boss_floor() -> void:
	var e := await _target(4)
	e.set_physics_process(false)
	var b: Node2D = load("res://scripts/world/boss_patterns.gd").new()
	b.boss = e
	b.set_process(false)
	b.set_physics_process(false)
	var line: Array = range(9).map(func(i: int) -> Vector2i: return G.cell_of(e) + Vector2i(i, 0))
	b._leave(line, 5.0, 0.0, {"state": "burning", "color": Color(1.0, 0.45, 0.2)})
	b._leave([line[0]], 5.0, 0.0, {"color": Color.WHITE})
	_check(_lights().size() >= 1 and _lights().size() <= 3, "o Muro de Cinzas ilumina a linha (%d luzes)" % _lights().size())
	b._hazards[0].left = 0.1
	_check(_lights().all(func(l: Dictionary) -> bool: return l.glow.call() > 0.0), "até o último instante")
	b._hazards.clear()
	await _wait(3)
	_check(_lights().is_empty(), "e apaga com ele")
	b.free()
	e.queue_free()
	await _reset()

## Clarões curtos não tomam o lugar de um fogo que ainda arde.
func _crowd() -> void:
	var light: Node = V.moment_light()
	light.add(_at(3), 40.0, Color.RED, 0.5, 0.0, func() -> float: return 1.0)
	for i in 30:
		light.add(_at(3), 40.0, Color.WHITE, 0.3, 0.5)
	_check(light.active() == light.MAX and _lights().size() == 1, "o fogo não apaga por outro clarão")
	light.clear()
