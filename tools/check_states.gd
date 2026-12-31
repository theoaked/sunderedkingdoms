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
