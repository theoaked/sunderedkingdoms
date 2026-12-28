extends "res://tools/check_menu_v8.gd"
## Habilidades de área e efeitos que ficam no chão (data/spells/area_skills.json):
##  - dados: cada uma das 16 árvores tem uma área instantânea e uma zona novas,
##    com passivas de raio e de duração; ícones, sons e textos conferem;
##  - cada uma das 32 atinge quem está na forma dela e poupa quem está fora;
##  - a zona dura o tempo descrito, some na morte do dono e na troca de mapa;
##  - as passivas aumentam raio, tempo, força e ritmo também nas magias antigas;
##  - acompanhar, perseguir, curar, proteger, crescer; mobs calmos ficam calmos;
##    a lentidão da zona não prolonga um atordoamento.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_area_skills.gd -- --save-path=<tmp>/
##   (com janela: --shots=<pasta> grava uma captura de cada habilidade)

const TILE := 32.0
var _spells: Dictionary
var _zone: Script
var _mods: Script
var _shots_dir := ""

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots_dir = a.substr(8)
	_spells = JSON.parse_string(FileAccess.get_file_as_string("res://data/spells/area_skills.json"))
	_zone = load("res://scripts/abilities/ground_zone.gd")
	_mods = load("res://scripts/abilities/area_mods.gd")
	_check_data()
	await _new_game("mage")
	_g("WorldManager").load_map_now("overworld")
	await _wait(6)
	_player().get_node("Stats").level = 40
	_place()
	await _wait(2)
	if _shots_dir.is_empty():
		_check_factors()
		await _check_shapes()
		await _check_passives()
		await _check_zone_life()
		await _check_zone_traits()
	else:
		await _take_shots()
		_g("GameAudio").stop_all()
		# Com --fixed-fps o mixer ainda precisa de tempo real para soltar os streams.
		for i in 20:
			OS.delay_msec(8)
			await process_frame
	_main.queue_free()
	await _wait(3)
	print("check_area_skills: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- dados -------------------------------------------------------------------

func _check_data() -> void:
	var ps := _g("PerkSystem")
	var sounds := {}
	var table: Dictionary = _g("GameAudio").SPELLS
	for k in table:
		for id in String(table[k]).split(" "):
			sounds[id] = k
	var seen := {}
	for tree in ps.all_tree_ids():
		var nodes: Dictionary = ps.get_nodes(tree)
		var burst := 0
		var zone := 0
		var bad: Array[String] = []
		var keys := {}
		for pid in nodes:
			var n: Dictionary = nodes[pid]
			for k in n.get("effects", {}):
				if _mods.CAPS.has(k):
					keys[k] = true
					if not String(ps.describe_effects({k: n.effects[k]})).contains("%"):
						bad.append("%s sem texto de %s" % [pid, k])
			if n.type != "active" or not _spells.has(n.spell):
				continue
			var sp: Dictionary = _spells[n.spell]
			seen[n.spell] = true
			burst += int(sp.has("shape"))
			zone += int(sp.has("zone"))
			var tid: String = n.get("cooldown_perk", "")
			if not nodes.has(tid) or tid != pid + "_tempo":
				bad.append("%s sem Cadência" % pid)
			var grow := nodes.values().filter(func(p): return pid in p.get("requires", []) and p.get("effects", {}).has("area_radius_pct"))
			if grow.is_empty():
				bad.append("%s sem passiva de raio" % pid)
			if sp.has("zone") and not nodes.values().any(func(p): return pid in p.get("requires", []) and p.get("effects", {}).has("zone_duration_pct")):
				bad.append("%s sem passiva de duração" % pid)
			if sp.has("zone") and not String(sp.description).contains("%d s" % int(sp.duration)):
				bad.append("%s: duração fora da descrição" % n.spell)
			if not sounds.has(n.spell):
				bad.append("%s sem som" % n.spell)
			if not ResourceLoader.exists("res://assets/sprites/spells/%s.png" % n.spell):
				bad.append("%s sem ícone" % n.spell)
			if (tree == "archer") != (sp.get("requires_weapon", []) == ["bow"]):
				bad.append("%s: arma exigida errada" % n.spell)
		_check(burst == 1 and zone == 1 and bad.is_empty() and keys.size() >= 3, "%s: uma área e uma zona novas, com passivas %s" % [tree, bad])
	_check(seen.size() == 32 and _spells.size() == 32, "32 habilidades novas, todas numa árvore (%d)" % seen.size())
	for icon in ["area_reach", "zone_linger", "zone_force", "zone_pace"]:
		_check(ResourceLoader.exists("res://assets/sprites/spells/%s.png" % icon), "ícone " + icon)

func _check_factors() -> void:
	var db := _g("SpellDB")
	var f := {"area_radius_pct": .5, "zone_duration_pct": .5, "zone_power_pct": .5, "zone_rate_pct": .25}
	var seal: Dictionary = _mods.apply(db.get_spell("ember_seal"), f)
	_check(is_equal_approx(seal.radius, 117.0) and int(seal.pulses) == 9 and is_equal_approx(seal.interval, .68) and is_equal_approx(seal.damage, 21.0),
		"selo antigo: raio, pulsos, ritmo e força (%s, %s, %s, %s)" % [seal.radius, seal.pulses, seal.interval, seal.damage])
	_check(is_equal_approx(db.get_spell("ember_seal").radius, 78.0), "a definição original não muda")
	_check(is_equal_approx(_mods.apply(db.get_spell("frost_nova"), f).radius, 135.0) and is_equal_approx(_mods.apply(db.get_spell("frost_nova"), f).damage, 16.0),
		"Nova de Gelo: raio sim, força de zona não")
	_check(is_equal_approx(_mods.apply(db.get_spell("healing_circle"), f).heal.radius, 144.0), "Círculo de Cura maior")
	_check(is_equal_approx(_mods.apply(db.get_spell("chain_lightning"), f).chain.radius, 120.0), "o salto da corrente não é área")
	_check(is_equal_approx(_mods.apply(db.get_spell("cataclysm"), f).chain.sub_radius, 84.0), "Cataclismo: explosões filhas maiores")
	_check(is_equal_approx(_mods.apply(db.get_spell("thief_caltrops"), f).lifetime, 45.0), "estrepes duram mais")
	var fire: Dictionary = db.get_spell("fire_bolt")
	_check(_mods.apply(fire, f).damage == fire.damage and _mods.reach(fire) == 0.0, "magia de alvo único fica igual")
	var st := _player().get_node("Stats")
	st.set_modifiers({"area_radius_pct": 5.0, "zone_duration_pct": 5.0, "zone_rate_pct": 5.0, "zone_power_pct": 5.0})
	_check(_mods.factors(st) == _mods.CAPS, "os bônus têm teto")
	st.set_modifiers({})
	_check(_mods.describe(db.get_spell("sea_of_flames")) == "raio 2,6 quadrados, 7 s no chão", "texto da área: " + _mods.describe(db.get_spell("sea_of_flames")))

# --- utilidades ---------------------------------------------------------------

func _place() -> void:
	var p := _player()
	p._mover.teleport(Vector2(31 * 32 + 16, 52 * 32 + 16))
	for e in get_nodes_in_group("enemy"):
		if e.global_position.distance_to(p.global_position) < 900.0:
			e.queue_free()

func _dummy(at: Vector2, mob := "wolf") -> Node2D:
	var p := _player()
	var e: Node2D = (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate()
	e.set("enemy_id", mob)
	var map: Node2D = _g("WorldManager").get_current_map()
	e.position = map.to_local(p.global_position + at)
	map.add_child(e)
	e.set_physics_process(false)
	e.neutral = false
	var s: Node = e.get_node("Stats")
	s.max_hp = 1000000
	s.hp = 1000000
	s.defense = 0
	return e

func _drop(list: Array) -> void:
	for e in list:
		e.remove_from_group("enemy")
		e.queue_free()

func _hp(e: Node) -> int:
	return e.get_node("Stats").hp

func _hurt(e: Node) -> bool:
	return _hp(e) < 1000000

func _full() -> void:
	var s := _player().get_node("Stats")
	s.hp = s.max_hp
	s.mana = 5000
	s.stamina = 5000

## Arma certa e a ativa no rank 1; mira fixa no ponto `at` do mundo.
func _ready_for(sid: String) -> void:
	var ps := _g("PerkSystem")
	ps.ranks.clear()
	ps.ranks[ps.spell_perk(sid)] = 1
	ps.apply_to_player()
	_player().get_node("Equipment").equip_direct("short_bow" if _spells[sid].has("requires_weapon") else "iron_sword")
	_full()

func _cast(sid: String, dir := Vector2.RIGHT, target := Vector2.INF) -> void:
	var p := _player()
	var sp: Dictionary = p.get_node("SpellCaster").ranked_spell(sid)
	if target == Vector2.INF:
		target = p.global_position + dir * minf(130.0, float(sp.get("range", 130)))
	load(sp.script).cast(p, sp, p.get_node("Stats"), dir, target)

func _zones() -> Array:
	return get_nodes_in_group("ground_zone").filter(func(z): return not z.is_queued_for_deletion())

func _clear_zones() -> void:
	for z in _zones():
		z.free()

## Espera `s` segundos de jogo em passos fixos (o headless corre mais rápido).
func _sleep(s: float) -> void:
	await create_timer(s, false).timeout

# --- formas -------------------------------------------------------------------

## Pontos (dentro, fora) relativos ao dono, para a mira à direita.
func _points(sp: Dictionary) -> Array:
	var r := float(sp.radius)
	var c := Vector2(130, 0) if sp.get("at_aim", false) else Vector2.ZERO
	match String(sp.get("shape", "zone")):
		"cone":
			return [Vector2(r - 8, 0), Vector2(-40, 0)]
		"line":
			return [Vector2(r - 8, 0), Vector2(r / 2, float(sp.width) / 2.0 + 10)]
		"scatter":
			return [c, c + Vector2(0, r + float(sp.hit_radius) + 12)]
	# A zona que persegue vai até o de dentro; o de fora fica além do passeio.
	return [c + Vector2(0, r - 8), c + Vector2(0, -r - (90 if sp.has("seek") else 12))]

func _check_shapes() -> void:
	# Em lotes, longe uns dos outros não é possível (a mira parte do player):
	# uma por vez, com o tempo de jogo acelerado.
	Engine.time_scale = 4.0
	for sid in _spells:
		var sp: Dictionary = _spells[sid]
		_ready_for(sid)
		var cd: float = _player().get_node("SpellCaster")._cast_spell(sid)
		var ok := cd > 0.0 and cd <= float(sp.cooldown)
		_clear_zones()
		var spots := _points(sp)
		var inside := _dummy(spots[0])
		var outside := _dummy(spots[1])
		# O disparo real acima usa a mira do sistema; deixa os impactos caírem.
		await _sleep(1.4 if String(sp.get("shape", "")) == "scatter" else 0.75)
		for e in [inside, outside]:
			var burn: Node = e.get_node_or_null("ItemBurn")
			if burn:
				burn.free()
			e.get_node("Stats").hp = 1000000
		_cast(sid)
		await _sleep(1.4 if String(sp.get("shape", "")) == "scatter" else 0.95)
		var extra := ""
		if sp.has("slow") and is_equal_approx(inside._slow_factor, 1.0):
			extra += " sem lentidão"
		if sp.has("dot") and not inside.has_node("ItemBurn"):
			extra += " sem queimadura"
		if (sp.has("bleed")) and not inside.has_node("ItemBurn"):
			extra += " sem sangramento"
		if sp.has("stun") and inside._slow_factor > .1:
			extra += " sem atordoar"
		_check(ok and _hurt(inside) and not _hurt(outside) and extra.is_empty() and _zones().size() == int(sp.has("zone")),
			"%s: lança, atinge dentro e poupa fora (%d, %d)%s" % [sid, 1000000 - _hp(inside), 1000000 - _hp(outside), extra])
		_clear_zones()
		_drop([inside, outside])
	Engine.time_scale = 1.0

# --- passivas -----------------------------------------------------------------

func _check_passives() -> void:
	var ps := _g("PerkSystem")
	var p := _player()
	_ready_for("ki_wave")
	var far := _dummy(Vector2(0, 100))
	_cast("ki_wave")
	var before := _hurt(far)
	for pid in ["path_ki_wave_gift", "path_fist_mandala_reach"]:
		ps.ranks[pid] = 3
	ps.apply_to_player()
	_check(is_equal_approx(p.get_node("Stats").get_mod("area_radius_pct"), .27), "as passivas somam 27% de raio")
	_cast("ki_wave")
	_check(not before and _hurt(far), "com as passivas, a onda alcança quem estava fora")
	_drop([far])
	# Uma magia antiga da mesma pessoa também cresce, giros inclusive.
	var base: Dictionary = _g("SpellDB").get_spell("frost_nova")
	_check(is_equal_approx(p.get_node("SpellCaster").ranked_spell("frost_nova").radius, base.radius * 1.27), "Nova de Gelo cresce junto")
	var side := _dummy(Vector2(64, 0))
	p.get_node("Stats").set_modifiers({})
	var spin: Dictionary = p.get_node("SpellCaster").ranked_spell("steel_orbit")
	load(spin.script)._spin_tick(p, spin, p.get_node("Stats"))
	var near_only := not _hurt(side)
	p.get_node("Stats").set_modifiers({"area_radius_pct": .5})
	spin = p.get_node("SpellCaster").ranked_spell("steel_orbit")
	load(spin.script)._spin_tick(p, spin, p.get_node("Stats"))
	_check(near_only and _hurt(side), "o giro passa dos 8 quadrados com raio extra")
	_drop([side])
	# Compra real pela árvore: a passiva exige a ativa.
	ps.ranks.clear()
	ps.points = 200
	_check(not ps.can_buy("path_sea_of_flames_linger"), "a passiva espera a ativa")
	for pid in ["path_prism_shards", "path_flame_wave", "path_flame_wave_gift", "path_sea_of_flames", "path_sea_of_flames_linger"]:
		for n in ps.max_rank(pid):
			if ps.can_buy(pid):
				ps.buy(pid)
	_check(ps.get_rank("path_sea_of_flames_linger") == 3, "Onda, Mar de Chamas e duração compráveis na ordem da árvore")
	var sea: Dictionary = p.get_node("SpellCaster").ranked_spell("sea_of_flames")
	_check(is_equal_approx(sea.duration, 7.0 * 1.3) and sea.radius > 84.0, "Mar de Chamas: %.1f s, raio %.0f" % [sea.duration, sea.radius])
	ps.reset_state()
	await _wait(2)

# --- duração ------------------------------------------------------------------

func _check_zone_life() -> void:
	var p := _player()
	var st := p.get_node("Stats")
	_ready_for("sea_of_flames")
	var mark := _dummy(Vector2(130, 0))
	_cast("sea_of_flames")
	var z: Node2D = _zones()[0]
	z.set_process(false)
	var seconds := 0.0
	while is_instance_valid(z) and not z.is_queued_for_deletion() and seconds < 20.0:
		z._process(.05)
		seconds += .05
	_check(absf(seconds - 7.0) < .11, "a zona dura 7 s (%.2f)" % seconds)
	_check(z.pulses == 12, "um pulso a cada 0,6 s (%d)" % z.pulses)
	await _wait(1)
	var normal: int = z.pulses if is_instance_valid(z) else 12
	st.set_modifiers({"zone_duration_pct": .5, "zone_rate_pct": .2})
	_cast("sea_of_flames")
	z = _zones()[0]
	z.set_process(false)
	seconds = 0.0
	while is_instance_valid(z) and not z.is_queued_for_deletion() and seconds < 20.0:
		z._process(.05)
		seconds += .05
	_check(absf(seconds - 10.5) < .11 and z.pulses == 21, "com passivas: %.2f s e %d pulsos (eram %d)" % [seconds, z.pulses, normal])
	st.set_modifiers({})
	await _wait(1)
	for i in 4:
		_cast("sea_of_flames")
	_check(_zones().size() == 2, "no máximo duas zonas da mesma magia (%d)" % _zones().size())
	_clear_zones()
	_drop([mark])
	_cast("sea_of_flames")
	st.is_dead = true
	await _wait(2)
	_check(_zones().is_empty(), "a morte do dono apaga a zona")
	st.is_dead = false
	_cast("sea_of_flames")
	_g("WorldManager").load_map_now("crypt")
	await _wait(4)
	_check(_zones().is_empty(), "a troca de mapa apaga a zona")
	_g("WorldManager").load_map_now("overworld")
	await _wait(6)
	_place()
	await _wait(2)

# --- características ----------------------------------------------------------

func _check_zone_traits() -> void:
	var p := _player()
	var st := p.get_node("Stats")
	_ready_for("blade_circle")
	_cast("blade_circle")
	var z: Node2D = _zones()[0]
	p._mover.teleport(p.global_position + Vector2(96, 0))
	await _wait(2)
	_check(z.global_position.distance_to(p.global_position) < 1.0, "a Ciranda acompanha o dono")
	_clear_zones()
	_ready_for("ancestral_tornado")
	var prey := _dummy(Vector2(130, 120))
	_cast("ancestral_tornado")
	z = _zones()[0]
	z.set_process(false)
	var d0 := z.global_position.distance_to(prey.global_position)
	for i in 10:
		z._process(.05)
	_check(d0 - z.global_position.distance_to(prey.global_position) > 25.0, "o Tornado persegue o inimigo")
	_clear_zones()
	_drop([prey])
	# Mob calmo dentro da zona.
	_ready_for("sea_of_flames")
	var calm := _dummy(Vector2(130, 0), "wolf")
	calm.neutral = true
	_cast("sea_of_flames")
	z = _zones()[0]
	z.pulse()
	_check(calm.is_calm() and not _hurt(calm), "mob calmo não é provocado pela zona")
	_clear_zones()
	_drop([calm])
	# Atordoado não fica preso para sempre.
	_ready_for("grasping_graves")
	var held := _dummy(Vector2(130, 0))
	held.apply_slow(.05, .5)
	_cast("grasping_graves")
	z = _zones()[0]
	z.set_process(false)
	z.pulse()
	_check(is_equal_approx(held._slow_time, .5), "a zona não renova o atordoamento")
	held._slow_time = 0.0
	held._slow_factor = 1.0
	z.pulse()
	_check(is_equal_approx(held._slow_factor, .4), "passado o atordoamento, vale a lentidão da zona")
	st.hp = 20
	z.pulse()
	_check(st.hp > 20, "as Covas drenam vida")
	_clear_zones()
	# Dano crescente.
	_ready_for("corruption_pool")
	st.set_modifiers({})
	_cast("corruption_pool")
	z = _zones()[0]
	z.set_process(false)
	var first := _hp(held)
	z._strike(held, 1.0)
	var small := first - _hp(held)
	first = _hp(held)
	z._strike(held, 1.0 + float(z.spell.ramp) * 10)
	_check(first - _hp(held) >= small * 1.7, "a Poça cresce a cada pulso (%d → %d)" % [small, first - _hp(held)])
	_clear_zones()
	# Raios: no máximo três alvos.
	var crowd := [held]
	for i in 5:
		crowd.append(_dummy(Vector2(110 + i * 10, 20)))
	for e in crowd:
		e.get_node("Stats").hp = 1000000
	_ready_for("static_storm")
	_cast("static_storm")
	z = _zones()[0]
	z.set_process(false)
	z.pulse()
	_check(crowd.filter(func(e): return _hurt(e)).size() == 3, "a Tempestade atinge três por pulso")
	_clear_zones()
	_drop(crowd)
	# Proteção, cura e recurso.
	_ready_for("bulwark_field")
	_cast("bulwark_field")
	z = _zones()[0]
	z.set_process(false)
	z.pulse()
	_check(is_equal_approx(st.get_mod("damage_reduction_pct"), .12), "Campo de Escudos protege quem está dentro")
	z.global_position += Vector2(200, 0)
	await _sleep(.9)
	z.pulse()
	_check(st.get_mod("damage_reduction_pct") < .01, "fora do campo, sem proteção")
	_clear_zones()
	for sid in ["garden_of_light", "radiant_wave", "bramble_grove", "solar_pillar"]:
		_ready_for(sid)
		st.hp = 10
		_cast(sid, Vector2.RIGHT, p.global_position)
		for zone in _zones():
			zone.pulse()
		_check(st.hp > 10, "%s cura o dono (+%d)" % [sid, st.hp - 10])
		_clear_zones()
	_ready_for("fist_mandala")
	var bag := _dummy(Vector2(40, 0))
	_cast("fist_mandala")
	z = _zones()[0]
	z.set_process(false)
	st.stamina = 1.0
	z.pulse()
	_check(st.stamina >= 3.0, "a Mandala devolve stamina")
	_clear_zones()
	_drop([bag])
	await _wait(1)

# --- capturas -----------------------------------------------------------------

func _take_shots() -> void:
	DirAccess.make_dir_recursive_absolute(_shots_dir)
	var night := _shots_dir.contains("noite")
	if night:
		_g("GameClock").minutes = 23.0 * 60.0
	for sid in _spells:
		_ready_for(sid)
		if _shots_dir.contains("max"):
			_player().get_node("Stats").set_modifiers({"area_radius_pct": .6})
		var foes := [_dummy(Vector2(110, 0)), _dummy(Vector2(140, 40)), _dummy(Vector2(-60, 30)), _dummy(Vector2(40, -60))]
		await _wait(3)
		_cast(sid)
		await _sleep(1.3 if _spells[sid].has("zone") else (.34 if _spells[sid].shape == "scatter" else .2 + float(_spells[sid].get("delay", 0))))
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var c := img.get_size() / 2
		img.get_region(Rect2i(c - Vector2i(330, 280), Vector2i(800, 560))).save_png(_shots_dir.path_join(sid + ".png"))
		_clear_zones()
		_drop(foes)
		await _sleep(.6)
	print("screenshot: %d" % _spells.size())
