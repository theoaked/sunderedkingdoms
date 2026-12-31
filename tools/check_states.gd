extends "res://tools/check_build.gd"
## Estados, reações e famílias (passos 3.1 a 3.3 do plano).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_states.gd -- --save-path=<tmp>/ [--shots=<pasta>]

var T: GDScript
var Items: GDScript

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	T = load("res://scripts/combat/states.gd")
	Items = load("res://scripts/combat/item_effects.gd")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	await _new_game("mage")
	P = _player()
	G = _g("Grid")
	D = P.dodge
	S = P.stats
	_g("WorldManager").load_map_now("overworld")
	await _wait(8)
	paused = false
	await _place(AT)
	for n in get_nodes_in_group("enemy_spawner") + get_nodes_in_group("enemy"):
		if n.global_position.distance_to(P.global_position) < 1500:
			n.queue_free()
	await _wait(3)
	S.max_hp = 1000
	S.hp = 1000
	_data()
	await _reactions()
	await _families()
	await _on_player()
	await _bush()
	await _aimed_bush()
	await _ember_trail()
	await _eagle_eye()
	await _plates()
	_g("GameAudio").stop_all()
	_main.queue_free()
	await _wait(4)
	print("check_states: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _data() -> void:
	var seen := {}
	var mobs: Node = _g("MobDB")
	for id: String in mobs._mobs:
		var mob = mobs._mobs[id]
		if mob is Dictionary and mob.has("max_hp"):
			_check(T.FAMILIES.has(mob.get("family", "")), "%s tem família" % id)
			seen[mob.get("family", "")] = true
	_check(seen.size() == 8, "oito famílias em uso (%d)" % seen.size())
	# Cada elemento das reações sai de dois ramos da roda ou mais.
	var areas := {}
	for id: String in _g("SpellDB").all_ids():
		var perk: Dictionary = _g("PerkSystem").get_perk(_g("PerkSystem").spell_perk(id))
		if perk.is_empty():
			continue
		var sp: Dictionary = _g("SpellDB").get_spell(id)
		var info: Dictionary = T.spell_hit(sp)
		var kinds: Array = [info.element, "heavy" if info.heavy else ""]
		for block in ["dot", "poison", "bleed", "wets"]:
			if sp.has(block):
				kinds.append({"poison": "poison", "bleed": "blood", "wets": "water"}.get(block, "") if block != "dot" else sp.dot.element)
		var on: Variant = sp.get("on_hit", {})
		if sp.get("script", "").ends_with("weapon_enchant.gd"):
			kinds.append(sp.get("element", ""))
		if on is Dictionary:
			kinds.append(on.get("element", ""))
		for k in kinds:
			areas.get_or_add(k, {})[perk.area] = true
	for el in ["fire", "ice", "water", "lightning", "poison", "blood", "shadow", "heavy"]:
		_check(areas.get(el, {}).size() >= 2, "%s vem de dois ramos (%s)" % [el, ", ".join(areas.get(el, {}).keys())])

func _dummy(id := "troll", off := Vector2i(2, 0)) -> Node2D:
	var e := await _wild(id, off)
	e.set_physics_process(false)
	return e

func _hit(e: Node, amount: int, element := "", heavy := false) -> int:
	return Items.deal_hit(P, e, amount, {"impact": "arcane", "element": element, "heavy": heavy, "crit": false})

func _reactions() -> void:
	var a := await _dummy()
	var b := await _dummy("troll", Vector2i(3, 0))
	var far := await _dummy("troll", Vector2i(12, 0))
	_hit(a, 100, "ice")
	_check(T.has(a, "cold"), "gelo deixa gelado")
	var hb: int = b.stats.hp
	_hit(a, 100, "", false)
	_check(T.has(a, "cold") and b.stats.hp == hb, "golpe leve não estilhaça")
	_hit(a, 100, "", true)
	_check(not T.has(a, "cold") and b.stats.hp < hb, "gelado + pesado: estilhaça e fere o vizinho (%d)" % (hb - b.stats.hp))
	_hit(a, 100, "fire")
	_check(T.has(a, "burning"), "fogo queima")
	_hit(a, 100, "ice")
	_check(T.has(a, "wet") and not T.has(a, "burning") and not T.has(a, "cold"), "gelo em chamas: apaga e molha")
	hb = b.stats.hp
	var hf: int = far.stats.hp
	_hit(a, 100, "lightning")
	_check(b.stats.hp < hb and far.stats.hp == hf and a.is_stunned(), "molhado + raio: salta para o vizinho e atordoa")
	_check(not T.has(a, "wet"), "a descarga gasta a água")
	# O vapor deixou uma poça, que molharia o alvo de novo.
	_dry()
	await create_timer(1.7).timeout
	T.clear(b)
	Items.apply_burn(a, "poison", 20.0, 6.0)
	hb = b.stats.hp
	var ha: int = a.stats.hp
	_hit(a, 100, "fire")
	_check(b.stats.hp < hb and ha - a.stats.hp > 150, "queimando + veneno: explode (%d e %d)" % [ha - a.stats.hp, hb - b.stats.hp])
	_check(T.list(a).is_empty(), "a combustão gasta os dois")
	Items.apply_burn(a, "blood", 5.0, 6.0)
	S.hp = 100
	_hit(a, 100, "shadow")
	_check(S.hp > 150, "sangrando + sombra: cura (%d)" % S.hp)
	var fed: int = S.hp
	_hit(a, 100, "shadow")
	_check(S.hp == fed, "não repete na mesma hora")
	T.apply(a, "wet", 5.0)
	_hit(a, 100, "fire")
	_check(not T.has(a, "burning"), "molhado não pega fogo")
	T.clear(a)
	T.apply(a, "marked", 5.0)
	ha = a.stats.hp
	_hit(a, 1000)
	var marked: int = ha - a.stats.hp
	T.clear(a)
	ha = a.stats.hp
	_hit(a, 1000)
	_check(marked > (ha - a.stats.hp) * 1.05, "marcado recebe mais (%d contra %d)" % [marked, ha - a.stats.hp])
	Items.apply_burn(a, "poison", 30.0, 3.0)
	ha = a.stats.hp
	await create_timer(1.3).timeout
	_check(absi(ha - a.stats.hp - 30) <= 1, "veneno: 30 por segundo, sem defesa (%d)" % (ha - a.stats.hp))
	for e in [a, b, far]:
		e.queue_free()
	await _wait(3)

func _dry() -> void:
	for p in get_nodes_in_group("ground_patch"):
		p.remove_from_group("ground_patch")
		p.queue_free()

func _families() -> void:
	for f: String in T.FAMILIES:
		_check(T.FAMILIES[f].weak != T.FAMILIES[f].strong, "%s: fraqueza e resistência diferentes" % T.FAMILY_NAMES[f])
	var e := await _dummy("frost_skeleton")
	var took := []
	for el in ["", "fire", "ice"]:
		T.clear(e)
		await create_timer(1.6).timeout
		var hp: int = e.stats.hp
		_hit(e, 1000, el)
		took.append(hp - e.stats.hp)
	_check(absf(float(took[1]) / took[0] - 1.25) < 0.03 and absf(float(took[2]) / took[0] - 0.75) < 0.03, "gelo: +25%% de fogo, −25%% de gelo (%s)" % [took])
	e.queue_free()
	await _wait(2)

func _on_player() -> void:
	var e := await _dummy("hellhound")
	S.hp = S.max_hp
	T.mob_hit(e, P, 50, true, "fire", false)
	_check(T.has(P, "burning"), "cão infernal queima o jogador")
	T.mob_hit(e, P, 50, true, "ice", false)
	_check(T.has(P, "wet") and not T.has(P, "burning"), "gelo apaga o fogo do jogador")
	T.clear(P)
	T.apply(P, "cold", 4.0)
	var hp: int = S.hp
	T.mob_hit(e, P, 200, true, "", false)
	_check(S.hp < hp and not T.has(P, "cold"), "pesado em jogador gelado estilhaça (%d)" % (hp - S.hp))
	T.apply(P, "poisoned", 4.0, 2.0)
	hp = S.hp
	T.mob_hit(e, P, 50, true, "fire", false)
	_check(hp - S.hp >= S.max_hp * 0.08, "veneno e fogo explodem no jogador (%d)" % (hp - S.hp))
	T.apply(P, "bleeding", 4.0, 1.0)
	e.stats.hp = 100
	T.mob_hit(e, P, 50, true, "shadow", false)
	_check(e.stats.hp > 100, "sombra em jogador sangrando cura a criatura")
	P.ailments.clear()
	_check(T.list(P).is_empty(), "limpar tira tudo")
	S.hp = S.max_hp
	e.queue_free()
	await _wait(2)

func _bush() -> void:
	var map: Node = _g("WorldManager").get_current_map()
	var objects: TileMapLayer = map.get_ground().get_node("../Objects")
	var spot := Vector2i.MAX
	for y in range(-14, 15):
		for x in range(-20, 21):
			var c := AT + Vector2i(x, y)
			var d := objects.get_cell_tile_data(c)
			if d and String(d.get_custom_data("name")).begins_with("bush") and G.is_walkable(c + Vector2i.RIGHT):
				spot = c
	_check(spot != Vector2i.MAX, "há arbusto por perto")
	if spot == Vector2i.MAX:
		return
	await _place(spot + Vector2i(3, 0))
	var e := await _dummy("troll", spot + Vector2i.RIGHT - AT)
	var bushes := func() -> int:
		return objects.get_used_cells().filter(func(c: Vector2i) -> bool:
			return absi(c.x - spot.x - 1) <= 1 and absi(c.y - spot.y) <= 1 and String(objects.get_cell_tile_data(c).get_custom_data("name")).begins_with("bush")).size()
	var stood: int = bushes.call()
	e._mover.teleport(G.cell_to_world(spot + Vector2i.RIGHT))
	_hit(e, 100, "fire")
	_check(bushes.call() == stood - 1, "um arbusto queima por golpe (%d)" % stood)
	await create_timer(0.3).timeout
	await _shot("arbusto.png")
	_check(T.has(e, "burning"), "e fere quem está perto")
	e.queue_free()
	await _place(AT)

## Lança a Seta de Fogo no ponto `at` (Vector2.INF = sem ponteiro, para a
## esquerda) e espera ela terminar.
func _fire_bolt(at: Vector2) -> void:
	if at == Vector2.INF:
		P._aim_source = P.AimSource.PAD
		P._stick_dir = Vector2.LEFT
		P._stick_time = Time.get_ticks_msec() / 1000.0
	else:
		P._aim_source = P.AimSource.MOUSE
		P._has_mouse_screen = true
		P._mouse_screen = P.get_canvas_transform() * at
	var caster: Node = P.get_node("SpellCaster")
	S.mana = S.max_mana
	caster.set_loadout(["fire_bolt"] as Array[String])
	_check(caster.cast(0), "a seta sai")
	for i in 120:
		await physics_frame
		if get_nodes_in_group("projectile").is_empty():
			break

func _flames() -> Array:
	return get_nodes_in_group("ground_flames").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())

func _clear_flames() -> void:
	for n in _flames():
		n.queue_free()
	await _wait(2)

func _is_bush(objects: TileMapLayer, c: Vector2i) -> bool:
	var d := objects.get_cell_tile_data(c)
	return d != null and String(d.get_custom_data("name")).begins_with("bush")

func _aimed_bush() -> void:
	await _clear_flames()
	var map: Node = _g("WorldManager").get_current_map()
	var objects: TileMapLayer = map.get_ground().get_node("../Objects")
	# Dois arbustos postos num corredor livre, a 3 e a 5 passos do jogador.
	var stand := Vector2i.MAX
	for y in range(-14, 15):
		for x in range(-20, 21):
			var c := AT + Vector2i(x, y)
			if stand == Vector2i.MAX and range(0, 9).all(func(i: int) -> bool: return G.is_walkable(c - Vector2i(i, 0)) and objects.get_cell_source_id(c - Vector2i(i, 0)) < 0):
				stand = c
	_check(stand != Vector2i.MAX, "há um corredor livre")
	var model: Vector2i = objects.get_used_cells().filter(func(c: Vector2i) -> bool: return _is_bush(objects, c))[0]
	var near := stand - Vector2i(3, 0)
	var far := stand - Vector2i(5, 0)
	var plant := func() -> void:
		for c: Vector2i in [near, far]:
			objects.set_cell(c, objects.get_cell_source_id(model), objects.get_cell_atlas_coords(model), objects.get_cell_alternative_tile(model))
	await _place(stand)
	S.hp = S.max_hp
	plant.call()
	await _fire_bolt(G.cell_to_world(far))
	_check(_is_bush(objects, near) and not _is_bush(objects, far) and _flames().size() == 1, "com o ponteiro, só queima o arbusto mirado")
	await _shot("arbusto_mirado.png")
	var e := await _dummy("troll", far + Vector2i.DOWN - AT)
	e._mover.teleport(G.cell_to_world(far) + Vector2(0, 32))
	await create_timer(0.7).timeout
	_check(T.has(e, "burning") and not T.has(P, "burning"), "quem chega depois queima")
	e.queue_free()
	await _clear_flames()
	plant.call()
	await create_timer(1.1).timeout
	await _fire_bolt(G.cell_to_world(stand - Vector2i(4, 0)))
	_check(_is_bush(objects, near) and _is_bush(objects, far), "passar por cima de um arbusto sem mirar nele não o acende")
	await create_timer(1.1).timeout
	await _fire_bolt(Vector2.INF)
	_check(not _is_bush(objects, near) and _is_bush(objects, far) and _flames().size() == 1, "sem ponteiro, queima o primeiro do caminho")
	await _clear_flames()
	objects.set_cell(stand - Vector2i(1, 0), objects.get_cell_source_id(model), objects.get_cell_atlas_coords(model), objects.get_cell_alternative_tile(model))
	objects.erase_cell(far)
	await create_timer(1.1).timeout
	await _fire_bolt(Vector2.INF)
	_check(_is_bush(objects, stand - Vector2i(1, 0)), "sem ponteiro, o arbusto colado em você não acende")
	objects.erase_cell(stand - Vector2i(1, 0))

func _ember_trail() -> void:
	await _clear_flames()
	var here := G.world_to_cell(P.global_position) as Vector2i
	await create_timer(1.1).timeout
	await _fire_bolt(P.global_position + Vector2(-200, 0))
	_check(_flames().is_empty(), "sem o talento a seta não deixa chamas")
	S.add_timed_modifier({"fire_bolt_ground_pct": 0.1}, 60.0)
	var e := await _dummy("troll", here - Vector2i(4, 0) - AT)
	e._mover.teleport(G.cell_to_world(here - Vector2i(4, 0)))
	await create_timer(1.1).timeout
	await _fire_bolt(e.global_position)
	_check(_flames().size() == 1 and _flames()[0].global_position.distance_to(e.global_position) < 40, "com o talento, chamas onde ela acertou")
	await _wait(6)
	await _shot("rastro_de_brasas.png")
	P.global_position = _flames()[0].global_position
	T.clear(P)
	await create_timer(0.8).timeout
	_check(T.has(e, "burning") and not T.has(P, "burning"), "queimam o inimigo e não quem atirou")
	await create_timer(2.6).timeout
	_check(_flames().is_empty(), "as chamas apagam em 3 s")
	e.queue_free()
	await _place(AT)

## Flecha de verdade, a `steps` passos. Devolve o alvo e o dano levado.
func _shoot(steps: int) -> Array:
	for p in get_nodes_in_group("projectile"):
		p.queue_free()
	var e := await _dummy("troll", Vector2i(steps, 0))
	return [e, await _arrow(e)]

func _arrow(e: Node2D) -> int:
	S.stamina = S.max_stamina
	P._aim_source = P.AimSource.MOUSE
	P._has_mouse_screen = true
	P._mouse_screen = P.get_canvas_transform() * e.global_position
	var hp: int = e.stats.hp
	P.get_node("SpellCaster")._cast_spell("arrow_basic", false)
	for i in 90:
		await physics_frame
		if e.stats.hp < hp:
			break
	return hp - e.stats.hp

func _eagle_eye() -> void:
	var w: Node = _g("PerkSystem")
	_check(w.get_perk("archer_m3").effects == {"far_mark_time": 3.0, "vs_marked_pct": 0.03}, "Olho de Águia marca de longe (%s)" % w.get_perk("archer_m3").effects)
	_check(w.get_perk("necromancer_l3").effects.has("vs_bleeding_pct") and w.get_perk("healer_m3").effects.has("vs_slowed_pct"), "Saber do Lich e Lança de Luz usam o que a classe causa")
	# Quem tem o talento de marcados precisa conseguir marcar.
	await _place(AT)
	P.equipment.equip_direct("short_bow")
	var shot := await _shoot(6)
	_check(shot[1] > 0 and not T.has(shot[0], "marked"), "sem o talento, a flecha não marca (%d)" % shot[1])
	shot[0].queue_free()
	await _wait(3)
	S.add_timed_modifier({"far_mark_time": 3.0, "vs_marked_pct": 0.03}, 600.0)
	shot = await _shoot(3)
	_check(shot[1] > 0 and not T.has(shot[0], "marked"), "de perto não marca (%d)" % shot[1])
	shot[0].queue_free()
	await _wait(3)
	shot = await _shoot(6)
	var e: Node2D = shot[0]
	_check(shot[1] > 0 and T.has(e, "marked") and T.time_left(e, "marked") <= 3.0, "a 6 passos marca por 3 s (%.1f)" % T.time_left(e, "marked"))
	var plain: int = T.before(null, e, 1000, "")
	_check(absi(T.before(P, e, 1000, "") - roundi(plain * 1.03)) <= 1, "marcado: +10%% de todos e +3%% seu (%d e %d)" % [plain, T.before(P, e, 1000, "")])
	T.clear(e)
	S.add_timed_modifier({"vs_slowed_pct": 0.07}, 600.0)
	plain = T.before(P, e, 1000, "")
	e.apply_slow(0.6, 2.0)
	_check(absi(T.before(P, e, 1000, "") - roundi(plain * 1.07)) <= 1, "lento: +7% com Lança de Luz")
	e.queue_free()
	await _wait(3)

func _plates() -> void:
	var e := await _dummy("troll", Vector2i(2, 0))
	for kind in ["burning", "poisoned", "bleeding", "marked"]:
		T.apply(e, kind, 8.0, 1.0)
	await _wait(20)
	var plate: Node
	for n in root.find_children("*", "Nameplate", true, false):
		if n.enemy == e:
			plate = n
	_check(plate != null and plate._states().size() == 3, "placa mostra no máximo três")
	T.apply(P, "cold", 8.0)
	_check(load("res://scenes/ui/hud_status.gd").lines_of(P).any(func(l): return T.NAMES.cold in l[0]), "o jogador vê os seus estados")
	await _shot("placa.png")
	e.queue_free()
