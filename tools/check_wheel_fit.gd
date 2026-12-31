extends "res://tools/check_ground.gd"
## Talentos que a própria classe aproveita, Projétil Mágico que persegue, poderes das formas
## do druida e o que mudou nas técnicas parecidas.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_wheel_fit.gd -- --save-path=<tmp>/ [--shots=<pasta>]

var C: Node
var Form: GDScript

func _ice() -> void:
	C = P.get_node("SpellCaster")
	Form = load("res://scripts/abilities/transmutation.gd")
	S.max_mana = 5000
	S.mana_regen_per_sec = 500.0
	S.max_stamina = 5000
	S.stamina = 5000
	_auras()
	await _states_of_class()
	await _bolt()
	await _boar()
	await _jackal()
	await _scorpion()
	await _root()
	await _orbit()
	await _pillar()
	await _sea()
	await _hounds()

func _shock() -> void: pass
func _vapor() -> void: pass
func _cloud() -> void: pass
func _bush_areas() -> void: pass
func _water() -> void: pass

func _gain(id: String, key: String) -> float:
	var had: float = S.get_mod(key)
	S.mana = S.max_mana
	S.stamina = S.max_stamina
	C._cast_spell(id)
	var got: float = S.get_mod(key) - had
	S._timed_mods.clear()
	return got

func _auras() -> void:
	S._timed_mods.clear()
	for row in [["guardian_aura", "damage_reduction_pct"], ["knight_shield_wall", "damage_reduction_pct"], ["paladin_divine_shield", "damage_reduction_pct"]]:
		var plain := _gain(row[0], row[1])
		S.add_timed_modifier({"aura_power_pct": 0.5}, 60.0)
		var had: float = S.get_mod(row[1])
		C._cast_spell(row[0])
		var more: float = S.get_mod(row[1]) - had
		_check(plain > 0.0 and is_equal_approx(more, plain * 1.5), "%s cresce com a força das auras (%.3f e %.3f)" % [row[0], plain, more])
		S._timed_mods.clear()
	var slow := _gain("knight_shield_wall", "move_speed_pct")
	S.add_timed_modifier({"aura_power_pct": 0.5}, 60.0)
	C._cast_spell("knight_shield_wall")
	_check(slow < 0.0 and is_equal_approx(S.get_mod("move_speed_pct"), slow), "o passo lento da Muralha não piora (%.2f)" % slow)
	S._timed_mods.clear()

func _hold(e: Node) -> void:
	e.set_physics_process(false)

## Cada técnica deixa o estado que os talentos da classe pedem.
func _states_of_class() -> void:
	for row in [["runic_forge", 1, "burning"], ["root_circle", 3, "wet"], ["thorn_eruption", 1, "poisoned"], ["thorn_eruption", 1, "bleeding"],
			["axe_storm", 1, "bleeding"], ["blade_circle", 1, "bleeding"]]:
		var e := await _target(row[1])
		_hold(e)
		await _cast(row[0], e.global_position)
		var t := 0
		while not T.has(e, row[2]) and t < 60:
			await physics_frame
			t += 1
		_check(T.has(e, row[2]), "%s deixa %s" % row.slice(0, 3).filter(func(v): return v is String))
		e.queue_free()
		await _wipe()

func _shots_out() -> Array:
	return get_nodes_in_group("projectile").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())

func _point(at: Vector2) -> void:
	P._aim_source = P.AimSource.MOUSE
	P._has_mouse_screen = true
	P._mouse_screen = P.get_canvas_transform() * at

func _bolt() -> void:
	var e := await _target(6)
	_hold(e)
	# A mira passa a dois passos do alvo: reto erraria.
	var off: Vector2 = e.global_position + Vector2(0, 58)
	_point(off)
	C.set_loadout(["magic_bolt"] as Array[String])
	C._cooldowns[0] = 0.0
	var hp: int = e.stats.hp
	_check(C.cast(0) and C.is_channeling() and _shots_out().is_empty(), "Projétil Mágico junta energia antes de sair")
	var frames := 0
	while _shots_out().is_empty() and frames < 60:
		await physics_frame
		frames += 1
	_check(frames >= 19 and frames <= 24, "sai 0,35 s depois (%d quadros)" % frames)
	var first: Vector2 = _shots_out()[0].direction if not _shots_out().is_empty() else Vector2.ZERO
	for i in 20:
		await physics_frame
	await _shot("projetil_curva.png")
	for i in 70:
		await physics_frame
	_check(hp > e.stats.hp and absf(first.angle_to(e.global_position - P.global_position)) > 0.2, "faz curva e acerta quem não estava na mira")
	# Quem está atrás ou longe do rumo não é perseguido.
	hp = e.stats.hp
	_point(P.global_position + Vector2(300, 0))
	C._cooldowns[0] = 0.0
	C.cast(0)
	for i in 110:
		await physics_frame
	_check(e.stats.hp == hp, "não volta para trás")
	e.queue_free()
	await _wipe()

func _become(id: String) -> void:
	S.mana = S.max_mana
	C._cast_spell(id)
	await _wait(2)

func _revert() -> void:
	var f: Node = Form.active_on(P)
	if f:
		f.end()
	await _wait(2)

func _hit_with_sword(e: Node2D) -> int:
	_point(e.global_position)
	# Dois golpes no mesmo quadro de física contariam como um só.
	await physics_frame
	await physics_frame
	P._attack_cd = 0.0
	S.stamina = S.max_stamina
	var hp: int = e.stats.hp
	P._primary_attack()
	return hp - e.stats.hp

func _sword() -> void:
	P.equipment.equip_direct("rusty_sword")
	C.set_primary("melee_strike")
	S.add_timed_modifier({"crit_chance": -2.0}, 600.0)

func _boar() -> void:
	_sword()
	await _become("boar_form")
	var f: Node = Form.active_on(P)
	var e := await _target(1)
	_hold(e)
	var plain := 0
	for i in 6:
		plain = maxi(plain, await _hit_with_sword(e))
		await _wait(1)
	_check(plain > 0 and not e.is_slowed(), "parado, o javali bate normal (%d)" % plain)
	var home: Vector2i = G.cell_of(P)
	for x in [1, 2, 3]:
		P._mover.teleport(G.cell_to_world(home + Vector2i(x % 2, 0)))
		await _wait(2)
	P._mover.teleport(G.cell_to_world(home))
	await _wait(2)
	_check(f.charging(), "três passos seguidos dão embalo")
	var strong := await _hit_with_sword(e)
	_check(strong > plain * 1.35 and e.is_slowed(), "a investida bate mais forte e atordoa (%d contra %d)" % [strong, plain])
	await _wait(2)
	_check(not f.charging() and await _hit_with_sword(e) < strong, "vale um golpe só")
	for x in [1, 2, 3, 4]:
		P._mover.teleport(G.cell_to_world(home + Vector2i(x % 2, 0)))
		await _wait(2)
	await create_timer(0.9).timeout
	_check(not f.charging(), "parar perde o embalo")
	e.queue_free()
	await _revert()
	await _place(home)

func _jackal() -> void:
	_sword()
	var home: Vector2i = G.cell_of(P)
	var e := await _target(3)
	_hold(e)
	_check(await _hit_with_sword(e) == 0 and G.cell_of(P) == home, "sem a forma, o golpe a 3 passos erra")
	await _become("jackal_form")
	_point(P.global_position + Vector2(200, 0))
	P._attack_cd = 0.0
	P._primary_attack()
	_check(G.cell_of(P) == home, "mirando para o outro lado não salta")
	await create_timer(0.1).timeout
	var leap := await _hit_with_sword(e)
	_check(leap > 0 and G.cell_distance(G.cell_of(P), G.cell_of(e)) == 1, "salta até ele e acerta (%d)" % leap)
	await _shot("chacal_salto.png")
	var plain := 0
	for i in 6:
		await _wait(1)
		plain = maxi(plain, await _hit_with_sword(e))
	_check(leap > plain * 1.2, "o golpe do salto é mais forte (%d contra %d)" % [leap, plain])
	await _place(home)
	_check(await _hit_with_sword(e) == 0 and G.cell_of(P) == home, "não salta de novo antes de 4 s")
	Form.active_on(P)._wait = 0.0
	_check(Form.can_pounce(P, e), "e depois volta a poder")
	e._mover.teleport(_at(5))
	await _wait(2)
	_check(not Form.can_pounce(P, e), "a 5 passos não alcança")
	e.queue_free()
	await _revert()
	await _place(home)

func _scorpion() -> void:
	_sword()
	var e := await _target(1)
	_hold(e)
	Items.force_procs = true
	await _hit_with_sword(e)
	_check(not T.has(e, "poisoned"), "sem a forma não envenena")
	await _become("scorpion_form")
	await _hit_with_sword(e)
	_check(T.has(e, "poisoned"), "o escorpião envenena nos acertos")
	Items.force_procs = false
	e.queue_free()
	await _revert()

func _root() -> void:
	var near := await _target(2)
	var far := await _target(6)
	_hold(near)
	_hold(far)
	await _become("elder_root_form")
	_check(near.is_slowed() and not far.is_slowed() and near.stats.hp == near.stats.max_hp, "ao surgir, a raiz prende quem está perto, sem ferir")
	await create_timer(0.4).timeout
	await _shot("raiz_prende.png")
	near._slow_factor = 1.0
	near._slow_time = 0.0
	near._mover.teleport(_at(1))
	await _wait(2)
	S.take_damage(5, near)
	_check(not near.is_slowed(), "de novo, só depois de 5 s")
	Form.active_on(P)._wait = 0.0
	far.stats.max_hp = 100000
	S.take_damage(5, far)
	_check(not near.is_slowed(), "apanhar de longe não prende")
	S.take_damage(5, near)
	_check(near.is_slowed(), "apanhar de perto prende")
	near.queue_free()
	far.queue_free()
	await _revert()
	_check(not S.damaged.get_connections().any(func(c): return c.callable.get_object() != null and c.callable.get_method() == "_on_damaged" and c.callable.get_object().get_script() == Form), "a forma desfeita para de escutar")

func _zone_of(id: String) -> Node2D:
	for n in get_nodes_in_group("ground_zone"):
		if not n.is_queued_for_deletion() and n.spell.name == _g("SpellDB").get_spell(id).name:
			return n
	return null

func _orbit() -> void:
	await _wipe()
	await _cast("rune_orbit", _at(2))
	var z := _zone_of("rune_orbit")
	z.age = z.spell.duration - 0.05
	z.left = 0.05
	z._next = 99.0
	# Por tempo de jogo: em máquina rápida ou ocupada, contar quadros não basta.
	for i in 120:
		await _wait(1)
		if not is_instance_valid(z) or z.is_queued_for_deletion():
			break
	await _wait(1)
	_check(_shots_out().size() == 8, "a Órbita solta oito runas no fim (%d)" % _shots_out().size())
	await _shot("orbita_fim.png")
	for n in _shots_out():
		n.queue_free()
	await _wipe()

func _pillar() -> void:
	var e := await _target(4)
	_hold(e)
	await _cast("solar_pillar", e.global_position)
	var z := _zone_of("solar_pillar")
	_check(z.radius < 60.0, "o Pilar é estreito (%.0f px)" % z.radius)
	var hp: int = e.stats.hp
	z.pulse()
	var pulse: int = hp - e.stats.hp
	z.age = z.spell.duration - 0.05
	z.left = 0.05
	z._next = 99.0
	hp = e.stats.hp
	# Por tempo de jogo: em máquina rápida ou ocupada, contar quadros não basta.
	for i in 120:
		await _wait(1)
		if not is_instance_valid(z) or z.is_queued_for_deletion():
			break
	await _wait(1)
	_check(hp - e.stats.hp > pulse * 1.8, "e explode no fim (%d contra %d por pulso)" % [hp - e.stats.hp, pulse])
	await _shot("pilar_fim.png")
	e.queue_free()
	await _wipe()

func _sea() -> void:
	await _cast("sea_of_flames", _at(5))
	var z := _zone_of("sea_of_flames")
	var small: float = z.radius
	await _shot("mar_comeco.png")
	z.age = z.spell.duration * 0.95
	z.left = z.spell.duration * 0.05
	z._next = 99.0
	await _wait(2)
	_check(z.radius > small * 1.6, "o Mar de Chamas se espalha (%.0f para %.0f px)" % [small, z.radius])
	await _shot("mar_fim.png")
	await _wipe()

func _hounds() -> void:
	for row in [["pact_hound", "burning"], ["snow_hunter", "cold"]]:
		var e := await _target(2)
		_hold(e)
		await _become(row[0])
		var t := 0
		while not T.has(e, row[1]) and t < 240:
			await physics_frame
			t += 1
		_check(T.has(e, row[1]), "a mordida de %s deixa %s" % row)
		load("res://scripts/abilities/summon.gd").dismiss_all(self)
		e.queue_free()
		await _wipe()
