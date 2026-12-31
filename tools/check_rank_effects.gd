extends "res://tools/check_area_skills.gd"
## As 40 peças dos postos 3 a 6 (data/items/reputacao_alta.json), em jogo:
##  - ficha: nome, espaço, preço, defesa e passivos batem com o livro (a tabela
##    BOOK foi copiada dele, não do JSON) e todo efeito tem texto no tooltip;
##  - efeito: cada peça é vestida, a situação dela é provocada com golpes, curas,
##    poções, rolamentos e inimigos de verdade, e o resultado é medido;
##  - regras: golpe corpo a corpo, soco, duas facas, flecha e magia contam; nada
##    sobra ao tirar a peça, ao morrer ou ao carregar; peças iguais não somam o
##    gatilho; a recarga resiste à troca de peça.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_rank_effects.gd -- --save-path=<tmp>/

const AXE := "hatchet"
const BASE := {"max_hp": 900, "max_mana": 500, "max_stamina": 400}
## id: [facção, posto, nome, espaço, preço, defesa, poder mágico, passivos]
const BOOK := {
	"belt_fallen_marker": ["court_bastiao", 3, "Cinto do Marco Deitado", "belt", 310, 1, 0, {"max_hp": 14}],
	"ring_seven_winters": ["court_bastiao", 4, "Anel dos Sete Invernos", "ring", 440, 0, 0, {"max_mana": 12}],
	"helm_open_canopy": ["court_bastiao", 5, "Elmo da Copa Aberta", "helmet", 610, 3, 0, {}],
	"plate_four_saplings": ["court_bastiao", 6, "Couraça das Quatro Mudas", "armor", 850, 5, 0, {}],
	"belt_five_triggers": ["market_guilda_bastiao", 3, "Cinto dos Cinco Gatilhos", "belt", 180, 1, 0, {"max_stamina": 8, "ranged_damage_pct": .03}],
	"hood_fifth_light": ["market_guilda_bastiao", 4, "Capuz da Quinta Luz", "helmet", 280, 2, 0, {}],
	"ring_patrol_pair": ["market_guilda_bastiao", 5, "Elo da Dupla de Ronda", "ring", 410, 0, 0, {"crit_chance": .02}],
	"coat_homecoming": ["market_guilda_bastiao", 6, "Casaco do Regresso", "armor", 590, 4, 0, {}],
	"ring_tenth_hour": ["court_altarrubra", 3, "Anel da Décima Hora", "ring", 690, 0, 0, {"max_hp": 18}],
	"sash_miller": ["court_altarrubra", 4, "Faixa da Moleira", "belt", 890, 1, 0, {"max_stamina": 14, "healing_received_pct": .05}],
	"helm_witness": ["court_altarrubra", 5, "Elmo da Testemunha", "helmet", 1180, 4, 0, {"stun_resist_pct": .12}],
	"jerkin_wire_handle": ["court_altarrubra", 6, "Gibão da Alça de Arame", "armor", 1560, 7, 0, {}],
	"belt_first_sheaf": ["market_guilda_altarrubra", 3, "Cinto do Primeiro Feixe", "belt", 460, 1, 0, {"max_hp": 16, "melee_damage_pct": .03}],
	"ring_hot_furrow": ["market_guilda_altarrubra", 4, "Anel do Sulco Quente", "ring", 650, 0, 0, {"crit_chance": .03}],
	"pants_scarecrow": ["market_guilda_altarrubra", 5, "Calças do Espantalho", "legs", 880, 3, 0, {"slow_resist_pct": .10}],
	"plate_last_harvest": ["market_guilda_altarrubra", 6, "Peitoral da Última Ceifa", "armor", 1220, 6, 0, {}],
	"belt_royal_pilot": ["court_porto_bruma", 3, "Cinturão do Prático Real", "belt", 840, 1, 0, {"max_mana": 16, "move_speed_pct": .03}],
	"ring_quarantine": ["court_porto_bruma", 4, "Sinete da Quarentena", "ring", 1100, 0, 0, {"magic_damage_pct": .04}],
	"circlet_veiled_light": ["court_porto_bruma", 5, "Diadema da Luz Encoberta", "helmet", 1460, 4, 5, {"cost_reduction_pct": .03}],
	"coat_dry_ledger": ["court_porto_bruma", 6, "Casaca do Livro Seco", "armor", 1960, 7, 0, {}],
	"sash_lower_deck": ["market_guilda_porto_bruma", 3, "Faixa do Convés Baixo", "belt", 550, 1, 0, {"max_stamina": 12, "ranged_damage_pct": .04}],
	"ring_three_houses": ["market_guilda_porto_bruma", 4, "Argola das Três Casas", "ring", 790, 0, 0, {"crit_chance": .03}],
	"pants_blue_boat": ["market_guilda_porto_bruma", 5, "Calças do Bote Azul", "legs", 1090, 4, 0, {}],
	"jacket_sewn_star": ["market_guilda_porto_bruma", 6, "Jaqueta da Estrela Cosida", "armor", 1490, 6, 0, {}],
	"belt_three_sluices": ["court_solmorto", 3, "Cinto das Três Comportas", "belt", 1360, 1, 0, {"max_mana": 22, "mana_regen": .45}],
	"ring_word_thirst": ["court_solmorto", 4, "Anel da Palavra Sede", "ring", 1740, 0, 0, {"magic_damage_pct": .05}],
	"crown_fired_clay": ["court_solmorto", 5, "Coroa de Barro Cozido", "helmet", 2280, 5, 6, {"max_hp": 20}],
	"robe_kept_name": ["court_solmorto", 6, "Veste do Nome Guardado", "armor", 2990, 9, 0, {}],
	"belt_fair_jar": ["market_guilda_solmorto", 3, "Cinto do Jarro Justo", "belt", 970, 1, 0, {"max_stamina": 18, "healing_received_pct": .04}],
	"ring_seventh_camel": ["market_guilda_solmorto", 4, "Aro do Sétimo Camelo", "ring", 1320, 0, 0, {"max_hp": 24}],
	"helm_boundary_stone": ["market_guilda_solmorto", 5, "Elmo da Pedra do Limite", "helmet", 1820, 5, 0, {}],
	"mail_open_grate": ["market_guilda_solmorto", 6, "Cota da Grade Aberta", "armor", 2490, 9, 0, {}],
	"belt_blue_door": ["court_fortefrio", 3, "Cinturão da Porta Azul", "belt", 2540, 2, 0, {"max_hp": 35, "healing_received_pct": .05}],
	"ring_struck_hour": ["court_fortefrio", 4, "Anel da Hora Riscada", "ring", 3250, 0, 0, {"max_mana": 24}],
	"helm_second_sun": ["court_fortefrio", 5, "Elmo do Segundo Sol", "helmet", 4190, 7, 7, {"damage_reduction_pct": .04}],
	"plate_two_birthdays": ["court_fortefrio", 6, "Armadura dos Dois Aniversários", "armor", 5560, 12, 0, {}],
	"belt_loaded_die": ["market_guilda_fortefrio", 3, "Cinto do Dado Viciado", "belt", 1650, 2, 0, {"max_stamina": 20}],
	"ring_double_ration": ["market_guilda_fortefrio", 4, "Sinete da Ração Dupla", "ring", 2260, 0, 0, {"max_hp": 32}],
	"greaves_silent_round": ["market_guilda_fortefrio", 5, "Perneiras da Ronda Surda", "legs", 3080, 6, 0, {"move_speed_pct": .05, "root_resist_pct": .15}],
	"mail_second_toll": ["market_guilda_fortefrio", 6, "Cota do Segundo Toque", "armor", 4350, 11, 0, {}],
}

var p: Node2D
var st: Node
var tr: Node
var ail: Node
var caster: Node
# Carregados em jogo: citar o class_name aqui compilaria antes dos autoloads.
var _effects: Script
var _ailments: Script
var _worn := ""
var _foes: Array = []

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	await _new_game("mage")
	_g("WorldManager").load_map_now("overworld")
	await _wait(6)
	p = _player()
	st = p.get_node("Stats")
	tr = p.get_node("ItemTriggers")
	ail = p.get_node("Ailments")
	caster = p.get_node("SpellCaster")
	_effects = load("res://scripts/combat/item_effects.gd")
	_ailments = load("res://scripts/combat/ailments.gd")
	_place()
	await _wait(3)
	_check_sheet()
	for id: String in BOOK:
		await _wear(id)
		_check_passives_of(id)
		var before := _oks + _fails.size()
		if has_method("_fx_" + id):
			await call("_fx_" + id)
			_check(_oks + _fails.size() > before, id + ": efeito medido")
	await _check_every_attack()
	await _check_cleanup()
	await _check_death_and_load()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(3)
	print("check_rank_effects: %d ok, %d falha(s), %d peças" % [_oks, _fails.size(), BOOK.size()])
	quit(0 if _fails.is_empty() else 1)

# --- ficha ------------------------------------------------------------------------

func _check_sheet() -> void:
	var db := _g("ItemDB")
	var shops: Dictionary = _g("ShopDB")._shops
	var known := {}
	for key in st.MODIFIER_KEYS:
		known[key] = true
	_check(JSON.parse_string(FileAccess.get_file_as_string("res://data/items/reputacao_alta.json")).size() == 40 and BOOK.size() == 40, "40 peças")
	for id: String in BOOK:
		var b: Array = BOOK[id]
		var it: Dictionary = db.get_item(id)
		var eq: Dictionary = it.get("equip", {})
		_check(it.name == b[2] and eq.slot == b[3] and int(eq.get("defense", 0)) == b[5] and int(eq.get("magic_power", 0)) == b[6]
			and it.faction == b[0] and not String(it.description).is_empty(), "%s: ficha do livro" % id)
		var offer: Array = shops["rank_" + b[0]].stock.filter(func(e): return e.item_id == id)
		_check(offer.size() == 1 and int(offer[0].rank) == b[1] and int(offer[0].price) == b[4], "%s: posto %d por %d" % [id, b[1], b[4]])
		var mods := {}
		for fx: Dictionary in it.effects:
			mods.merge(fx.get("mods", {}))
			mods.merge(fx.get("do", {}).get("mods", {}))
		_check(mods.keys().all(func(k): return known.has(k)), "%s: modificadores conhecidos %s" % [id, mods.keys()])
		var lines: Array = _effects.describe_lines(it.effects)
		var plain := "\n".join(lines)
		_check(not lines.is_empty() and not plain.contains("%s") and not plain.contains("_") and not plain.contains("<null>"), "%s: texto %s" % [id, plain])
		if "--texts" in OS.get_cmdline_user_args():
			print(it.name, " | ", " ; ".join(lines).replace("[/color]", "").replace("[color=", "<"))
		_check(ResourceLoader.exists("res://assets/sprites/items/%s.png" % id), id + ": ícone")

# --- utilidades --------------------------------------------------------------------

func _mods_now(extra := {}) -> void:
	var mods := BASE.duplicate()
	mods["crit_chance"] = -1.0
	mods.merge(extra, true)
	st.set_modifiers(mods)

## Veste só estas peças, sem recargas, com as barras cheias e sem inimigos.
func _wear(ids: Variant, weapon := "") -> void:
	_drop(_foes.filter(func(f): return is_instance_valid(f)))
	_foes.clear()
	p.release_target_lock()
	_effects.force_procs = false
	_ailments.force_procs = false
	var eq := p.get_node("Equipment")
	for s in eq.SLOTS:
		eq.slots[s] = ""
	eq._on_equipment_changed("ring")
	st.skills = {}
	for id: String in ([ids] if ids is String else ids):
		_worn = id
		if eq.get_item("ring") == id:
			eq.slots["ring2"] = id
			eq._on_equipment_changed("ring2")
		else:
			eq.equip_direct(id)
	if not weapon.is_empty():
		eq.equip_direct(weapon)
	_mods_now()
	tr.reset()
	ail.clear()
	st.clear_barriers()
	st.invulnerable = false
	_full_up()
	await _wait(2)
	_full_up()

func _full_up() -> void:
	st.mana_regen_per_sec = 0.0
	st.stamina_regen_per_sec = 0.0
	st.hp = st.max_hp
	st.mana = st.max_mana
	st.stamina = st.max_stamina
	st._heal_fraction = 0.0

## Adianta o tempo do jogador sem esperar.
func _pass(seconds: float) -> void:
	while seconds > 0.0001:
		var step := minf(0.05, seconds)
		tr._process(step)
		ail._process(step)
		st._process(step)
		seconds -= step

func _foe(at := Vector2(32, 0), hp := 1000000) -> Node2D:
	var e := _dummy(at)
	e._crit_chance = 0.0
	e._on_hit = []
	e.get_node("Stats").max_hp = hp
	e.get_node("Stats").hp = hp
	_foes.append(e)
	return e

func _near(a: float, b: float, slack := 0.02) -> bool:
	return absf(a - b) <= slack

func _aim(foe: Node2D) -> void:
	p._set_lock_target(foe)

## Um golpe com a arma da mão. Devolve o dano no alvo.
func _swing(foe: Node2D) -> int:
	_aim(foe)
	p._attack_cd = 0.0
	st.stamina = maxf(st.stamina, 60.0)
	var hp := _hp(foe)
	p._try_attack()
	return hp - _hp(foe)

## Dispara `spell` pela barra ou como ataque padrão e espera o projétil.
func _shoot(foe: Node2D, spell: String, skill := true) -> int:
	# A flecha pesada atravessa e ainda voa quando o alvo seguinte aparece.
	for shot in get_nodes_in_group("projectile"):
		shot.free()
	_aim(foe)
	var hp := _hp(foe)
	caster._cast_spell(spell, skill)
	for i in 90:
		await physics_frame
		if _hp(foe) < hp:
			break
	return hp - _hp(foe)

func _dash(roll: bool) -> void:
	for d in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT]:
		p._facing = d
		if p.start_dash(2, 14.0, roll):
			break
	_check(p.is_dashing(), "avanço começou")
	for i in 120:
		await physics_frame
		if not p.is_dashing():
			break

func _drink(id: String) -> void:
	var inv := p.get_node("Inventory")
	inv._quick_ready_at = 0.0
	inv.add_item(id, 1)
	for i in inv.slots.size():
		if inv.slots[i].get("item_id", "") == id:
			inv.use_item(i)
			return

func _check_passives_of(id: String) -> void:
	var b: Array = BOOK[id]
	var eq := p.get_node("Equipment")
	var mods: Dictionary = b[7]
	var bad: Array[String] = []
	for k: String in mods:
		if not is_equal_approx(float(st.get_equip_modifiers().get(k, 0.0)), mods[k]):
			bad.append(k)
	for k: String in st.get_equip_modifiers():
		if not mods.has(k):
			bad.append("a mais: " + k)
	_check(bad.is_empty(), "%s: passivos %s" % [id, bad])
	_check(st.defense == b[5] and int(eq.get_magic_power()) == b[6], "%s: defesa %d e poder %d em jogo" % [id, st.defense, eq.get_magic_power()])
	# Os máximos sobem de verdade e voltam ao tirar.
	for k: String in ["max_hp", "max_mana", "max_stamina"]:
		if mods.has(k):
			var on := float(st.get(k))
			eq.slots[b[3]] = ""
			eq._on_equipment_changed(b[3])
			_check(is_equal_approx(on - float(st.get(k)), mods[k]), "%s: %s +%s" % [id, k, mods[k]])
			eq.slots[b[3]] = id
			eq._on_equipment_changed(b[3])
	_full_up()

func _heal_of(amount: int, direct := true) -> int:
	var hp: int = st.hp
	st.heal(amount, direct)
	return st.hp - hp

func _damage(track: String, skill := "") -> int:
	return st.compute_damage(1000, track, false, skill)

func _set_hp(part: float) -> void:
	st.hp = roundi(st.max_hp * part)
	st.hp_changed.emit(st.hp, st.max_hp)

## Golpe de inimigo que tira `amount` de vida, já descontada a defesa.
func _hit_for(foe: Node, amount: int) -> void:
	foe.strike(p, st.past_defense(amount))

# --- Bastião --------------------------------------------------------------------------

func _fx_belt_fallen_marker() -> void:
	ail.root(2.0)
	_check(_near(ail.left("root"), 2.0), "fora de combate a imobilização não encurta")
	_pass(7.0)
	var foe := _foe()
	_hit_for(foe, 5)
	ail.root(2.0)
	_check(_near(ail.left("root"), 1.4), "primeira imobilização 30%% menor (%.2f s)" % ail.left("root"))
	for i in 6:
		_pass(5.0)
		_hit_for(foe, 5)
	_hit_for(foe, 5)
	ail.root(2.0)
	_check(_near(ail.left("root"), 2.0), "a segunda do mesmo combate dura inteira, mesmo com a recarga pronta")
	_pass(30.0)
	_check(not tr.in_combat(), "o combate acabou")
	# De ponta a ponta: a Raiz-Mãe prende com o próprio golpe.
	foe._on_hit = _g("MobDB").get_mob("raiz_mae").on_hit
	_ailments.force_procs = true
	_hit_for(foe, 5)
	_check(_near(ail.left("root"), 1.5 * .7), "golpe da Raiz-Mãe prende por %.2f s" % ail.left("root"))
	_check(p.get_input_dir() == Vector2i.ZERO and not p.start_dash(1, 10.0, true), "preso não rola")

func _fx_ring_seven_winters() -> void:
	st.mana = 100.0
	_pass(6.8)
	_check(_near(st.mana, 100.0), "nada antes dos 7 s")
	_pass(0.4)
	_check(_near(st.mana, 102.0), "2 de mana aos 7 s")
	_pass(30.0)
	_check(_near(st.mana, 102.0), "uma vez só")
	_hit_for(_foe(), 3)
	_pass(6.8)
	_check(_near(st.mana, 102.0), "sofrer dano reinicia a conta")
	_pass(0.4)
	_check(_near(st.mana, 104.0), "e rende de novo")

func _fx_helm_open_canopy() -> void:
	_set_hp(0.6)
	_check(_heal_of(100) == 100, "acima da metade: cura normal")
	_set_hp(0.4)
	var got := _heal_of(100)
	_check(got == 108, "abaixo da metade: 100 vira %d" % got)

func _fx_plate_four_saplings() -> void:
	var foe := _foe()
	_set_hp(0.31)
	_hit_for(foe, 40)
	_check(st.barrier() == 22 and _near(st.barrier_left(), 5.0), "barreira %d por %.1f s" % [st.barrier(), st.barrier_left()])
	var hp: int = st.hp
	_hit_for(foe, 30)
	_check(absi(hp - st.hp - 8) <= 1 and st.barrier() == 0, "a barreira segura 22 de 30 (tirou %d, sobrou %d)" % [hp - st.hp, st.barrier()])
	_set_hp(0.31)
	_hit_for(foe, 40)
	_check(st.barrier() == 0, "recarga de 45 s")
	_pass(45.1)
	_set_hp(0.31)
	_hit_for(foe, 40)
	_check(st.barrier() == 22, "volta depois da recarga")
	_pass(4.8)
	_check(st.barrier() == 22, "ainda de pé aos 4,8 s")
	_pass(0.3)
	_check(st.barrier() == 0, "acaba aos 5 s")

func _fx_belt_five_triggers() -> void:
	_check(_damage("ranged") == 1030 and _damage("melee") == 1000, "dano à distância +3%% (%d)" % _damage("ranged"))

func _fx_hood_fifth_light() -> void:
	for weapon: String in [AXE, "iron_dagger"]:
		await _wear(_worn, weapon)
		var foe := _foe()
		var first := _swing(foe)
		var second := _swing(foe)
		_check(first == roundi(second * 1.08) and second > 0, "%s: vida cheia %d, depois %d" % [weapon, first, second])
	for spell: String in ["arrow_shot", "fire_bolt"]:
		await _wear(_worn, "short_bow" if spell == "arrow_shot" else "")
		var foe := _foe(Vector2(96, 0))
		_mods_now({"ranged_damage_pct": 4.0, "magic_damage_pct": 4.0})
		var first: int = await _shoot(foe, spell)
		var second: int = await _shoot(foe, spell)
		_check(first == roundi(second * 1.08) and second > 0, "%s: vida cheia %d, depois %d" % [spell, first, second])

func _ally(kind := "summon_wolf") -> Node:
	caster._cast_spell(kind)
	await _wait(3)
	var allies := get_nodes_in_group("ally")
	return allies[0] if not allies.is_empty() else null

func _fx_ring_patrol_pair() -> void:
	var alone: float = p.get_move_speed()
	var ally: Node2D = await _ally()
	_check(ally != null, "lobo invocado")
	ally.set_physics_process(false)
	ally.global_position = p.global_position + Vector2(90, 0)
	var ally_alone: float = ally.move_speed
	_pass(0.05)
	_check(is_equal_approx(p.get_move_speed(), alone * 1.02) and is_equal_approx(ally._speed(), ally_alone * 1.02), "perto: os dois 2% mais rápidos")
	ally.global_position = p.global_position + Vector2(100, 0)
	_pass(0.05)
	_check(is_equal_approx(p.get_move_speed(), alone) and is_equal_approx(ally._speed(), ally_alone), "a 100 px acaba para os dois")
	ally.global_position = p.global_position + Vector2(40, 0)
	_pass(0.05)
	p.get_node("Equipment").slots["ring"] = ""
	p.get_node("Equipment")._on_equipment_changed("ring")
	_check(is_equal_approx(p.get_move_speed(), alone) and is_equal_approx(ally._speed(), ally_alone), "tirar o anel limpa os dois")
	ally.dismiss()
	await _crit_gain(0.02)

## Chance de crítico medida em 40 mil sorteios.
func _crit_gain(expected: float) -> void:
	st.set_modifiers(BASE)
	p.get_node("Equipment").slots["ring"] = _worn
	p.get_node("Equipment")._on_equipment_changed("ring")
	seed(7)
	var crits := 0
	for i in 40000:
		st.compute_damage(100, "melee")
		crits += int(st.last_hit_crit)
	_check(_near(crits / 40000.0, expected, 0.004), "crítico medido: %.2f%%" % (crits / 400.0))
	_mods_now()

func _fx_coat_homecoming() -> void:
	st.stamina = 100.0
	await _dash(true)
	_check(_near(st.stamina, 105.0), "rolar devolve 5 de vigor (%.1f)" % st.stamina)
	await _dash(true)
	_check(_near(st.stamina, 105.0), "recarga de 8 s")
	_pass(8.0)
	await _dash(false)
	_check(_near(st.stamina, 105.0), "avanço não é rolamento")
	await _dash(true)
	_check(_near(st.stamina, 110.0), "de novo depois da recarga")

# --- Altarrubra --------------------------------------------------------------------------

func _fx_ring_tenth_hour() -> void:
	await _wear(_worn, AXE)
	var foe := _foe()
	var bolt: Dictionary = _g("SpellDB").get_spell("fire_bolt")
	for i in 9:
		_swing(foe)
	_check(_near(caster.effective_cost(bolt), 25.0), "9 acertos: preço cheio")
	_swing(foe)
	_check(_near(caster.effective_cost(bolt), 22.5) and _near(caster.effective_cost(bolt, false), 25.0), "10º acerto: habilidade 10% mais barata, ataque padrão não")
	var mana: float = st.mana
	caster._cast_spell("fire_bolt")
	_check(_near(mana - st.mana, 22.5) and _near(caster.effective_cost(bolt), 25.0), "gasta o desconto uma vez")
	for i in 10:
		_swing(foe)
	_pass(5.8)
	_check(_near(caster.effective_cost(bolt), 22.5), "espera até 6 s")
	_pass(0.4)
	_check(_near(caster.effective_cost(bolt), 25.0), "e some")

func _fx_sash_miller() -> void:
	_set_hp(0.2)
	_check(_heal_of(100) == 105 and _heal_of(100, false) == 105, "cura recebida +5%")

func _fx_helm_witness() -> void:
	ail.stun(1.0)
	_check(_near(ail.left("stun"), 0.88), "atordoamento de 1 s dura %.2f" % ail.left("stun"))
	_check(not caster.cast(0) and _ailments.blocks(p), "atordoado não conjura")

func _fx_jerkin_wire_handle() -> void:
	_set_hp(0.5)
	_drink("mana_potion")
	_check(st.barrier() == 0, "poção de mana não conta")
	_drink("health_potion")
	_check(st.barrier() == 28 and _near(st.barrier_left(), 4.0), "poção de vida: barreira %d" % st.barrier())
	_pass(4.1)
	_drink("health_potion")
	_check(st.barrier() == 0, "recarga de 30 s")
	_pass(26.0)
	_drink("health_potion")
	_check(st.barrier() == 28, "de novo aos 30 s")

func _fx_belt_first_sheaf() -> void:
	_check(_damage("melee") == 1030 and _damage("ranged") == 1000, "corpo a corpo +3%")

func _fx_ring_hot_furrow() -> void:
	await _wear(_worn, AXE)
	var foe := _foe()
	p._attack_cd = 0.0
	_swing(foe)
	st.stamina = 100.0
	_effects.deal_hit(p, foe, 10, {"crit": false})
	_check(_near(st.stamina, 100.0), "golpe comum não rende")
	_mods_now({"crit_chance": 1.0})
	st.stamina = 200.0
	_swing(foe)
	var after: float = st.stamina
	_pass(1.0)
	st.stamina = 200.0
	_swing(foe)
	_check(_near(after - st.stamina, 3.0), "crítico devolve 3 de vigor, com recarga de 5 s")
	_pass(4.1)
	st.stamina = 200.0
	_swing(foe)
	_check(_near(st.stamina, after), "e volta a render")
	await _crit_gain(0.03)

func _fx_pants_scarecrow() -> void:
	var speed: float = p.get_move_speed()
	ail.slow(0.6, 2.0)
	_check(_near(ail.left("slow"), 1.8) and is_equal_approx(p.get_move_speed(), speed * 0.6), "lentidão de 2 s dura %.2f" % ail.left("slow"))
	_pass(1.9)
	_check(is_equal_approx(p.get_move_speed(), speed), "e a velocidade volta")

func _fx_plate_last_harvest() -> void:
	await _wear(_worn, AXE)
	_set_hp(0.5)
	var hp: int = st.hp
	_swing(_foe(Vector2(32, 0), 3))
	var gain := roundi(st.max_hp * 0.04)
	_check(st.hp - hp == gain, "derrubar cura %d de %d" % [st.hp - hp, st.max_hp])
	_swing(_foe(Vector2(32, 0), 3))
	_check(st.hp - hp == gain, "recarga de 12 s")
	_pass(12.1)
	var foe := _foe(Vector2(32, 0), 3)
	_effects.deal_hit(p, foe, 50, {"direct": false})
	_check(st.hp - hp == gain, "dano periódico não conta")
	_swing(_foe(Vector2(32, 0), 3))
	_check(st.hp - hp == gain * 2, "de novo depois da recarga")

# --- Porto da Bruma -----------------------------------------------------------------------

func _speed_gain(pct: float) -> void:
	_check(is_equal_approx(p.get_move_speed(), p.speed * (1.0 + pct)), "velocidade +%d%%" % roundi(pct * 100))

func _fx_belt_royal_pilot() -> void:
	_speed_gain(0.03)

func _fx_ring_quarantine() -> void:
	_check(_damage("magic") == 1040, "dano mágico +4%")
	_set_hp(0.5)
	st.heal(5)
	ail.poison(5.0, 20.0)
	_check(ail.has("poison"), "envenenado")
	st.heal(5)
	_check(not ail.has("poison"), "a cura leva o veneno (e a cura anterior não gastou a recarga)")
	await _wait(2)
	ail.poison(5.0, 20.0)
	st.heal(5)
	_check(ail.has("poison"), "recarga de 30 s")
	tr._process(30.1)
	st.heal(5)
	_check(not ail.has("poison"), "de novo depois da recarga")

func _fx_circlet_veiled_light() -> void:
	_check(_near(caster.effective_cost(_g("SpellDB").get_spell("fire_bolt")), 24.25), "custo -3%")

func _fx_coat_dry_ledger() -> void:
	var foe := _foe(Vector2(96, 0))
	for i in 3:
		caster._cast_spell("fire_bolt")
	_check(_near(st.max_mana - st.mana, 75.0), "fora de combate não rende")
	await _wait(40)
	_pass(7.0)
	st.mana = 400.0
	_hit_for(foe, 5)
	caster._cast_spell("fire_bolt")
	caster._cast_spell("fire_bolt")
	_check(_near(st.mana, 350.0), "50 gastos: nada ainda")
	caster._cast_spell("fire_bolt")
	_check(_near(st.mana, 333.0), "75 gastos: devolve 8 (%.1f)" % st.mana)
	for i in 3:
		caster._cast_spell("fire_bolt")
	_check(_near(st.mana, 258.0), "recarga de 15 s")
	await _wait(40)
	_pass(16.0)
	_hit_for(foe, 5)
	caster._cast_spell("fire_bolt")
	_check(_near(st.mana, 233.0), "sair do combate zerou a conta")

func _fx_sash_lower_deck() -> void:
	_check(_damage("ranged") == 1040, "dano à distância +4%")

func _fx_ring_three_houses() -> void:
	await _wear(_worn, AXE)
	var a := _foe(Vector2(32, 0))
	st.stamina = 100.0
	for i in 4:
		_effects.deal_hit(p, a, 5, {"crit": false})
	_check(_near(st.stamina, 100.0), "o mesmo alvo não conta três vezes")
	var b := _foe(Vector2(32, 32))
	_effects.deal_hit(p, b, 5, {"crit": false})
	_pass(5.2)
	var c := _foe(Vector2(32, -32))
	_effects.deal_hit(p, c, 5, {"crit": false})
	_check(_near(st.stamina, 100.0), "fora dos 5 s não vale")
	_pass(5.2)
	st.stamina = 200.0
	_swing(a)
	var spent: float = 200.0 - st.stamina
	_check(_hurt(b) and _hurt(c), "o golpe pega os três")
	st.stamina = 200.0
	_swing(a)
	_check(_near((200.0 - st.stamina) - spent, 6.0), "três alvos num golpe devolvem 6; recarga de 12 s")

func _fx_pants_blue_boat() -> void:
	for roll in [false, true]:
		await _dash(roll)
		_speed_gain(0.08)
		_pass(2.1)
		_speed_gain(0.0)
		await _dash(roll)
		_speed_gain(0.0)
		_pass(8.0)

func _fx_jacket_sewn_star() -> void:
	await _wear(_worn, "short_bow")
	_mods_now({"ranged_damage_pct": 9.0})
	var foe := _foe(Vector2(96, 0))
	tr._still = 0.0
	var plain: int = await _shoot(foe, "arrow_shot")
	_pass(2.1)
	var still: int = await _shoot(foe, "arrow_shot")
	_check(still == roundi(plain * 1.12) and plain > 0, "parado 2 s: %d vira %d" % [plain, still])
	_pass(2.5)
	var again: int = await _shoot(foe, "arrow_shot")
	_check(again == plain, "recarga de 5 s")
	_pass(5.0)
	await _dash(false)
	_check(tr._still < 0.5, "andar zera a conta")

# --- Solmorto ------------------------------------------------------------------------------

func _fx_belt_three_sluices() -> void:
	st.mana = 100.0
	st._process(10.0)
	_check(_near(st.mana, 104.5), "0,45 de mana por segundo")

func _fx_ring_word_thirst() -> void:
	var bolt: Dictionary = _g("SpellDB").get_spell("fire_bolt")
	_check(_damage("magic") == 1050, "dano mágico +5%")
	_check(_near(caster.effective_cost(bolt), 25.0), "mana cheia: preço cheio")
	st.mana = st.max_mana * 0.2
	st.spend_mana(1.0)
	_check(_near(caster.effective_cost(bolt), 23.75), "abaixo de 25%%: %.2f" % caster.effective_cost(bolt))
	st.gain_mana(300.0)
	_check(_near(caster.effective_cost(bolt), 25.0), "e volta")

func _fx_crown_fired_clay() -> void:
	_check(caster._magic_power() == 6, "poder mágico chega às magias")

func _fx_robe_kept_name() -> void:
	_set_hp(0.3)
	caster._cast_spell("renew")
	_check(st.barrier() == 0, "regeneração não é cura direta")
	caster._cast_spell("heal_self")
	_check(st.barrier() == 38 and _near(st.barrier_left(), 5.0), "curar levanta barreira de %d" % st.barrier())
	_pass(5.1)
	caster._cast_spell("heal_self")
	_check(st.barrier() == 0, "recarga de 20 s")
	_pass(15.0)
	caster._cast_spell("radiant_wave")
	_check(st.barrier() == 38, "cura em área também é direta")

func _fx_belt_fair_jar() -> void:
	_set_hp(0.2)
	_check(_heal_of(100) == 104, "cura recebida +4%")

func _fx_ring_seventh_camel() -> void:
	var foe := _foe()
	foe.strike(p, 100)
	_check(st.max_hp - st.hp == 100, "golpe comum: 100")
	foe._crit_chance = 1.0
	foe.strike(p, 100)
	_check(st.max_hp - st.hp == 250, "o crítico entra inteiro")
	foe._crit_chance = 0.0
	_full_up()
	foe.strike(p, 100)
	_check(st.max_hp - st.hp == 88, "depois dele, 12%% a menos (%d)" % (st.max_hp - st.hp))
	_pass(3.1)
	_full_up()
	foe._crit_chance = 1.0
	foe.strike(p, 10)
	foe._crit_chance = 0.0
	_full_up()
	foe.strike(p, 100)
	_check(st.max_hp - st.hp == 100, "3 s, com recarga de 25 s")

func _fx_helm_boundary_stone() -> void:
	var foe := _foe()
	_aim(foe)
	st.stamina = 100.0
	_hit_for(foe, 5)
	_check(_near(st.stamina, 100.0), "sem escudo não apara")
	await _wear([_worn, "wooden_shield"])
	foe = _foe()
	var back := _foe(Vector2(-32, 0))
	_aim(foe)
	st.stamina = 100.0
	_hit_for(back, 5)
	_check(_near(st.stamina, 100.0), "golpe pelas costas não apara")
	_hit_for(foe, 5)
	_check(_near(st.stamina, 106.0), "aparar devolve 6 de vigor")
	_hit_for(foe, 5)
	_check(_near(st.stamina, 106.0), "recarga de 6 s")
	_pass(6.1)
	_hit_for(foe, 5)
	_check(_near(st.stamina, 112.0), "de novo")

func _fx_mail_open_grate() -> void:
	var foe := _foe()
	_set_hp(0.26)
	_hit_for(foe, 30)
	var hp: int = st.hp
	var total := roundi(st.max_hp * 0.08)
	_pass(2.05)
	_check(st.hp > hp and st.hp - hp < total, "aos poucos (%d)" % (st.hp - hp))
	_pass(2.05)
	_check(st.hp - hp == total, "8%% em 4 s: %d de %d" % [st.hp - hp, st.max_hp])
	foe.strike(p, 1)
	for i in 10:
		_pass(5.0)
		foe.strike(p, 1)
	_check(tr.cooldown_left(_worn) <= 0.0 and tr.in_combat(), "recarga pronta, mesmo combate")
	_set_hp(0.26)
	_hit_for(foe, 30)
	hp = st.hp
	_pass(4.2)
	_check(st.hp == hp, "uma vez por combate")
	_pass(10.0)
	_set_hp(0.26)
	_hit_for(foe, 30)
	hp = st.hp
	_pass(4.2)
	_check(st.hp - hp == total, "vale no combate seguinte")

# --- Fortefrio -----------------------------------------------------------------------------

func _fx_belt_blue_door() -> void:
	_set_hp(0.2)
	_check(_heal_of(100) == 105, "cura recebida +5%")

func _fx_ring_struck_hour() -> void:
	ail.stun(1.0)
	_pass(0.9)
	_check(st.barrier() == 0, "nada durante o atordoamento")
	_pass(0.2)
	_check(st.barrier() == 36 and st.barrier_left() > 3.8, "ao acabar: barreira %d" % st.barrier())
	_pass(5.0)
	ail.stun(1.0)
	_pass(1.1)
	_check(st.barrier() == 0, "recarga de 24 s")

func _fx_helm_second_sun() -> void:
	var foe := _foe()
	foe.strike(p, 103)
	_check(st.max_hp - st.hp == 96, "100 depois da defesa viram %d" % (st.max_hp - st.hp))

func _fx_plate_two_birthdays() -> void:
	_set_hp(0.5)
	st.heal(100)
	_pass(3.2)
	_check(st.hp == roundi(st.max_hp * 0.5) + 100, "acima de 40% não volta")
	_set_hp(0.3)
	st.heal(100, false)
	_pass(3.2)
	_check(st.hp == roundi(st.max_hp * 0.3) + 100, "cura indireta não volta")
	_set_hp(0.3)
	var hp: int = st.hp
	st.heal(100)
	_pass(2.8)
	_check(st.hp == hp + 100, "ainda não")
	_pass(0.3)
	_check(st.hp == hp + 125, "3 s depois voltam 25")
	_set_hp(0.3)
	st.heal(100)
	_pass(3.2)
	_check(st.hp == hp + 100, "recarga de 24 s")

func _fx_belt_loaded_die() -> void:
	await _wear(_worn, AXE)
	var foe := _foe()
	st.set_modifiers(BASE)
	_effects.force_procs = true
	var hits: Array[int] = []
	for i in 12:
		hits.append(_swing(foe))
	_effects.force_procs = false
	var plain := hits[0]
	_check(hits[5] == roundi(plain * 1.5) and hits[11] == hits[5] and hits.count(plain) == 10, "só o 6º golpe ganha a chance: %s" % [hits])
	# A chance somada, medida em 40 mil sextos golpes.
	seed(11)
	for normal: float in [0.0, 0.3]:
		st.set_modifiers(BASE.merged({"crit_chance": normal}))
		var crits := 0
		for i in 40000:
			tr._count[_worn + ":1"] = 5
			st.compute_damage(100, "melee")
			var hit := {"crit": st.last_hit_crit}
			tr.before_hit(foe, 100, hit)
			crits += int(hit.crit)
		_check(_near(crits / 40000.0, normal + 0.06, 0.008), "6 pontos sobre %d%%: %.1f%%" % [normal * 100, crits / 400.0])

func _fx_ring_double_ration() -> void:
	_set_hp(0.5)
	st.stamina = 100.0
	_drink("health_potion")
	_check(_near(st.stamina, 108.0), "poção de vida devolve 8 de vigor")
	_drink("health_potion")
	_check(_near(st.stamina, 108.0), "recarga de 20 s")
	_pass(20.1)
	_drink("small_health_potion")
	_check(_near(st.stamina, 116.0), "a pequena também vale")

func _fx_greaves_silent_round() -> void:
	_speed_gain(0.05)
	ail.root(1.0)
	_check(_near(ail.left("root"), 0.85), "imobilização de 1 s dura %.2f" % ail.left("root"))

func _fx_mail_second_toll() -> void:
	# Volta ao meio da clareira: os testes anteriores empurram até a borda.
	p._mover.teleport(Vector2(31 * 32 + 16, 52 * 32 + 16))
	await _wear(_worn, AXE)
	var foe := _foe()
	var plain := _swing(foe)
	_check(_swing(foe) == plain and plain > 0, "sem esquiva: golpe normal")
	p._facing = Vector2i.DOWN
	_check(p.start_dash(2, 14.0, true), "rolou")
	var hp: int = st.hp
	foe.strike(p, 50)
	_check(st.hp == hp, "o golpe passou direto")
	for i in 120:
		await physics_frame
		if not p.is_dashing():
			break
	await _back_to(foe)
	var twice := _swing(foe)
	_check(twice == plain + roundi(plain * 0.2), "repete 20%%: %d + %d" % [plain, twice - plain])
	_check(_swing(foe) == plain, "só o primeiro golpe")
	tr._dodged = 0.0
	_check(_swing(foe) == plain, "recarga de 10 s")
	_pass(10.1)
	tr._dodged = 3.1
	_check(_swing(foe) == plain, "depois de 3 s já não vale")
	tr._dodged = 2.9
	_check(_swing(foe) == twice, "até 3 s vale")

func _back_to(foe: Node2D) -> void:
	p._mover.teleport(foe.global_position - Vector2(32, 0))
	await _wait(1)

# --- regras gerais ---------------------------------------------------------------------------

## Um golpe direto de cada jeito conta uma vez.
func _check_every_attack() -> void:
	var key := "ring_tenth_hour:1"
	for case: Array in [[AXE, "melee"], ["", "soco"], ["short_bow", "arrow_basic"], ["", "wind_spark"], ["", "fire_bolt"], [AXE, "whirlwind"], ["", "frost_nova"]]:
		await _wear("ring_tenth_hour", case[0])
		var foe := _foe(Vector2(32, 0))
		match String(case[1]):
			"melee": _swing(foe)
			"soco":
				_aim(foe)
				p._attack_cd = 0.0
				p._try_punch()
			_:
				await _shoot(foe, case[1])
		await _wait(20)
		_check(int(tr._count.get(key, 0)) == 1, "%s conta um acerto (%s)" % [case[1], tr._count.get(key, 0)])
	await _wear("ring_tenth_hour", "iron_dagger")
	p.get_node("Equipment").equip_direct("iron_dagger", true)
	_check(p.get_node("Equipment").is_dual_wielding(), "duas facas")
	var foe := _foe()
	for i in 4:
		_swing(foe)
	_check(int(tr._count.get(key, 0)) == 4, "duas facas: as duas mãos contam")
	# Veneno e corrente de outro item não contam.
	_effects.apply_burn(foe, "poison", 20.0, 2.0)
	await _wait(90)
	_check(int(tr._count.get(key, 0)) == 4, "dano por segundo não conta")

func _check_cleanup() -> void:
	var eq := p.get_node("Equipment")
	# Tirar a peça no meio do efeito.
	await _wear("jerkin_wire_handle")
	_set_hp(0.5)
	_drink("health_potion")
	_check(st.barrier() == 28, "barreira de pé")
	eq.unequip("armor")
	_check(st.barrier() == 0, "tirar a peça derruba a barreira")
	eq.equip_direct("jerkin_wire_handle")
	_drink("health_potion")
	_check(st.barrier() == 0 and tr.cooldown_left("jerkin_wire_handle") > 25.0, "vestir de novo não zera a recarga")
	await _wear("pants_blue_boat")
	await _dash(false)
	_check(tr.running().size() == 1, "bônus na lista da tela")
	eq.unequip("legs")
	_speed_gain(0.0)
	_check(tr.running().is_empty() and st.get_state_modifiers().is_empty(), "tirar a peça acaba com o bônus")
	await _wear("plate_two_birthdays")
	_set_hp(0.2)
	st.heal(100)
	eq.unequip("armor")
	var hp: int = st.hp
	_pass(4.0)
	_check(st.hp == hp, "cura marcada some com a peça")
	# Duas peças iguais: um gatilho só.
	await _wear(["ring_double_ration", "ring_double_ration"])
	_check(eq.get_item("ring") == eq.get_item("ring2"), "dois sinetes iguais")
	_set_hp(0.5)
	st.stamina = 100.0
	_drink("health_potion")
	_check(_near(st.stamina, 108.0), "dois iguais rendem 8, não 16")
	await _wear(["ring_word_thirst", "ring_word_thirst"])
	st.mana = 20.0
	_pass(0.05)
	_check(_near(st.get_mod("cost_reduction_pct"), 0.05, 0.001), "condição de peças iguais não soma")
	# Repetir a barreira renova, não soma.
	await _wear("robe_kept_name")
	st.set_barrier("x", 10, 5.0)
	st.set_barrier("x", 10, 5.0)
	_check(st.barrier() == 10, "barreira da mesma origem não soma")
	st.clear_barriers()

func _check_death_and_load() -> void:
	await _wear(["pants_blue_boat", "jerkin_wire_handle"])
	var foe := _foe(Vector2(64, 0))
	await _dash(false)
	_set_hp(0.5)
	_drink("health_potion")
	ail.poison(1.0, 30.0)
	ail.slow(0.5, 30.0)
	_check(st.barrier() == 28 and tr.running().size() == 1, "efeitos em curso")
	foe.strike(p, 100000)
	_check(st.is_dead and st.barrier() == 0 and tr.running().is_empty() and st.get_state_modifiers().is_empty(), "a morte limpa os efeitos")
	_check(not ail.has("slow") and not ail.has("poison"), "e o que os inimigos puseram")
	paused = false
	p.revive_at(p.global_position)
	await _wait(2)
	_check(not st.is_dead and tr.cooldown_left("jerkin_wire_handle") > 20.0, "a recarga continua depois de reviver")
	_speed_gain(0.0)
	var screen := get_first_node_in_group("death_screen")
	if screen and screen.visible:
		screen.hide()
	paused = false
	# Salvar e carregar: a peça volta vestida, os efeitos em curso não.
	_pass(31.0)
	_set_hp(0.5)
	_drink("health_potion")
	ail.slow(0.5, 30.0)
	_check(st.barrier() == 28, "barreira antes de salvar")
	var data: Dictionary = p.serialize()
	p.deserialize(data)
	await _wait(2)
	_check(p.get_node("Equipment").get_item("armor") == "jerkin_wire_handle" and st.barrier() == 0 and not ail.has("slow"), "carregar: peça vestida, nada em curso")
	_set_hp(0.5)
	_drink("health_potion")
	_check(st.barrier() == 28, "e o efeito funciona na partida carregada")
