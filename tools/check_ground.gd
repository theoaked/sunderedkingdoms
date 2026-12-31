extends "res://tools/check_states.gd"
## Manchas no chão: gelo, poça, choque, nuvem que explode e áreas de fogo no mato.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_ground.gd -- --save-path=<tmp>/ [--shots=<pasta>]

var Patch: GDScript
var Zone: GDScript
var objects: TileMapLayer

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	T = load("res://scripts/combat/states.gd")
	Items = load("res://scripts/combat/item_effects.gd")
	Patch = load("res://scripts/combat/ground_patch.gd")
	Zone = load("res://scripts/abilities/ground_zone.gd")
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
	objects = _g("WorldManager").get_current_map().get_ground().get_node("../Objects")
	await _place(_corridor())
	await _ice()
	await _shock()
	await _vapor()
	await _cloud()
	await _bush_areas()
	await _water()
	_g("GameAudio").stop_all()
	_main.queue_free()
	await _wait(4)
	print("%s: %d ok, %d falha(s)" % [get_script().resource_path.get_file().get_basename(), _oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

## Lugar com nove passos livres à esquerda.
func _corridor() -> Vector2i:
	for y in range(-14, 15):
		for x in range(-20, 21):
			var c := AT + Vector2i(x, y)
			if range(0, 9).all(func(i: int) -> bool: return G.is_walkable(c - Vector2i(i, 0)) and objects.get_cell_source_id(c - Vector2i(i, 0)) < 0):
				return c
	return AT

func _patches(kind := "") -> Array:
	return get_nodes_in_group("ground_patch").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion() and (kind.is_empty() or n.kind == kind))

func _wipe() -> void:
	for n in _patches() + get_nodes_in_group("ground_zone") + _flames():
		n.queue_free()
	T.clear(P)
	await _wait(2)

func _at(steps: int) -> Vector2:
	return P.global_position - Vector2(32 * steps, 0)

func _target(steps: int, id := "troll") -> Node2D:
	var e := await _dummy(id, Vector2i(2, 0))
	e.stats.max_hp = 100000
	e.stats.hp = 100000
	e._mover.teleport(_at(steps))
	return e

func _cast(id: String, at: Vector2) -> void:
	P._aim_source = P.AimSource.MOUSE
	P._has_mouse_screen = true
	P._mouse_screen = P.get_canvas_transform() * at
	var caster: Node = P.get_node("SpellCaster")
	S.mana = S.max_mana
	S.stamina = S.max_stamina
	caster.set_loadout([id] as Array[String])
	caster._cooldowns[0] = 0.0
	_check(caster.cast(0), "%s sai" % id)
	for i in 120:
		await physics_frame
		if get_nodes_in_group("projectile").is_empty():
			break

func _ice() -> void:
	await _cast("ice_lance", _at(5))
	_check(_patches().is_empty(), "sem o talento a lança não deixa gelo")
	S.add_timed_modifier({"ice_lance_ground": 4.0}, 600.0)
	var e := await _target(4)
	await _cast("ice_lance", e.global_position)
	_check(_patches("ice").size() == 1 and _patches()[0].global_position.distance_to(e.global_position) < 40, "com o talento, gelo onde ela acertou")
	T.clear(e)
	P.global_position = _patches()[0].global_position
	await create_timer(0.6).timeout
	_check(T.has(e, "cold") and not T.has(P, "cold"), "esfria o inimigo, não você")
	P.global_position += Vector2(32 * 4, 0)
	await _shot("gelo.png")
	T.clear(e)
	await _cast("fire_bolt", e.global_position)
	_check(_patches("ice").is_empty() and _patches("puddle").size() == 1, "fogo derrete o gelo numa poça só (%s)" % [_patches().map(func(p): return p.kind)])
	T.clear(e)
	await create_timer(0.5).timeout
	_check(T.has(e, "wet"), "a poça molha")
	await _shot("poca.png")
	Patch.touch(P, "ice", 20, _patches()[0].global_position)
	_check(_patches("ice").size() == 1 and _patches().size() == 1, "gelo congela a poça")
	await create_timer(3.3).timeout
	_check(_patches().is_empty(), "e some em 3 s")
	for i in 9:
		Patch.lay("ice", P, _at(4) + Vector2(0, (i - 4) * 100), 40.0, 4.0)
	_check(_patches().size() <= Patch.MAX, "no máximo %d manchas (%d)" % [Patch.MAX, _patches().size()])
	e.queue_free()
	await _wipe()

func _shock() -> void:
	var e := await _target(4)
	var out := await _target(7)
	var puddle: Node2D = Patch.lay("puddle", P, e.global_position, 40.0, 5.0)
	P.global_position = puddle.global_position + Vector2(20, 0)
	await create_timer(0.5).timeout
	_check(T.has(P, "wet"), "a poça molha você também")
	var hp: Array = [e.stats.hp, out.stats.hp, S.hp]
	Patch.touch(P, "lightning", 200, puddle.global_position)
	await _wait(3)
	await _shot("choque.png")
	await create_timer(2.6).timeout
	var took: int = hp[0] - e.stats.hp
	_check(took >= 80 and took <= 200, "o choque soma perto de 60%% do golpe (%d de 200)" % took)
	_check(out.stats.hp == hp[1] and S.hp >= hp[2], "não fere quem está fora, nem você")
	_check(puddle == null or puddle.shock_left <= 0.0, "o choque acaba")
	await _wipe()
	P.global_position = _at(-4)
	e.queue_free()
	out.queue_free()
	await _place(_corridor())

func _vapor() -> void:
	var e := await _target(3)
	for pair in [["ice", "fire"], ["fire", "ice"]]:
		await _wipe()
		T.clear(e)
		await create_timer(1.6).timeout
		_hit(e, 100, pair[0])
		_hit(e, 100, pair[1])
		_check(T.has(e, "wet") and _patches("puddle").size() == 1 and _patches().size() == 1, "%s e %s: o vapor deixa uma poça" % pair)
	T.clear(e)
	await _wipe()
	e._mover.teleport(_at(2))
	await _cast("frost_nova", e.global_position)
	_check(T.has(e, "cold"), "a Nova de Gelo deixa gelado")
	e.queue_free()
	await _wipe()

func _cloud() -> void:
	var e := await _target(4)
	var out := await _target(8)
	var spell: Dictionary = _g("SpellDB").get_spell("toxic_cloud")
	_check(spell.get("flammable", false), "a nuvem é inflamável")
	Zone.cast(P, spell, S, Vector2.LEFT, e.global_position)
	await _wait(4)
	var zone: Node = get_nodes_in_group("ground_zone")[0]
	T.clear(e)
	var hp: int = e.stats.hp
	zone.pulse()
	var one: int = hp - e.stats.hp
	T.clear(e)
	hp = e.stats.hp
	var far_hp: int = out.stats.hp
	# Passa por dentro da nuvem sem ter ninguém na mira.
	e._mover.teleport(e.global_position + Vector2(0, 32))
	await _fire_bolt(_at(4))
	await _shot("nuvem.png")
	var burst: int = hp - e.stats.hp
	_check(get_nodes_in_group("ground_zone").filter(func(n): return not n.is_queued_for_deletion()).is_empty(), "a seta que atravessa a nuvem a explode")
	_check(burst >= one * 6 and burst <= one * 13, "com o dano que faltava (%d; um pulso é %d)" % [burst, one])
	_check(out.stats.hp == far_hp or out.stats.hp > far_hp - 100, "sem ferir quem está fora (%d)" % (far_hp - out.stats.hp))
	_check(T.has(e, "burning") and not T.has(e, "poisoned"), "quem estava dentro queima")
	Zone.cast(P, spell, S, Vector2.LEFT, _at(4))
	await _wait(2)
	T.mob_hit(e, P, 10, false, "fire", false)
	Patch.touch(e, "fire", 10, _at(4), 10.0)
	_check(not get_nodes_in_group("ground_zone").filter(func(n): return not n.is_queued_for_deletion()).is_empty(), "fogo de criatura não explode a sua nuvem")
	e.queue_free()
	out.queue_free()
	await _wipe()

func _plant(cells: Array) -> void:
	var model: Vector2i = objects.get_used_cells().filter(func(c: Vector2i) -> bool: return _is_bush(objects, c))[0]
	for c: Vector2i in cells:
		objects.set_cell(c, objects.get_cell_source_id(model), objects.get_cell_atlas_coords(model), objects.get_cell_alternative_tile(model))

func _bush_areas() -> void:
	var here: Vector2i = G.world_to_cell(P.global_position)
	var standing := func(cells: Array) -> int: return cells.filter(func(c: Vector2i) -> bool: return _is_bush(objects, c)).size()
	var row := range(3, 8).map(func(i: int) -> Vector2i: return here - Vector2i(i, 0))
	_plant(row)
	var before: int = standing.call(row)
	await _cast("meteor", _at(5))
	await create_timer(0.6).timeout
	_check(before - standing.call(row) == T.BUSHES, "o Meteoro acende até %d arbustos (%d)" % [T.BUSHES, before - standing.call(row)])
	await _shot("meteoro.png")
	for c in row:
		objects.erase_cell(c)
	await _wipe()
	var sides := [here - Vector2i(3, 0), here + Vector2i(3, 0), here - Vector2i(1, 0)]
	_plant(sides)
	await _cast("flame_wave", _at(4))
	await _wait(3)
	_check(not _is_bush(objects, sides[0]) and _is_bush(objects, sides[1]) and _is_bush(objects, sides[2]), "a Onda queima só o que está à frente e longe de você")
	for c in sides:
		objects.erase_cell(c)
	await _wipe()

func _water() -> void:
	var ground: TileMapLayer = _g("WorldManager").get_current_map().get_ground()
	var spot := Vector2i.MAX
	for c in ground.get_used_cells():
		if T.Footing.surface_at(G.cell_to_world(c)) == "water" and G.is_walkable(c) and T.Footing.surface_at(G.cell_to_world(c + Vector2i.RIGHT)) == "water" and G.is_walkable(c + Vector2i.RIGHT):
			spot = c
			break
	_check(spot != Vector2i.MAX, "há água rasa no mapa")
	await _place(spot)
	_check(Patch.lay("ice", P, G.cell_to_world(spot), 40.0, 4.0) == null and Patch.lay("puddle", P, G.cell_to_world(spot), 40.0, 4.0) == null, "água de verdade não vira mancha")
	var e := await _dummy("troll", Vector2i(2, 0))
	e._mover.teleport(G.cell_to_world(spot + Vector2i.RIGHT))
	var hp: int = e.stats.hp
	Patch.touch(P, "lightning", 200, G.cell_to_world(spot))
	_check(_patches("water").size() == 1, "raio na água rasa a eletrifica")
	await create_timer(0.6).timeout
	await _shot("agua.png")
	_check(e.stats.hp < hp, "e fere quem está nela (%d)" % (hp - e.stats.hp))
	e.queue_free()
	await _wipe()
