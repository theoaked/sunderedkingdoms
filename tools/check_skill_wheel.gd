extends "res://tools/check_menu_v8.gd"
## Checagem da roda de talentos (data/perks/wheel.json, perk_system.gd,
## skill_wheel.gd, perk_tree.gd):
##  - dados: ligações, efeitos conhecidos, magias, tudo alcançável de toda
##    origem com a ordem dos anéis;
##  - regras: origem única, vizinhança, anéis, Segunda Origem, caminho, reset,
##    save (ida e volta, save antigo);
##  - rank das técnicas, o que elas herdaram e cada pedra-chave, medidos;
##  - tela: mouse, controle, busca, caminho, sexto espaço, cabe em 1280×720.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_skill_wheel.gd -- --save-path=<tmp>/ [--shots=<pasta>]

const FLAGS := ["self_resurrect", "portal_return", "untargetable", "blood_cost", "second_origin"]
var _toasts: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	super(cond, msg)
	if cond:
		print("  ok: ", msg)

func _ps() -> Node:
	return _g("PerkSystem")

func _st() -> Node:
	return _player().get_node("Stats")

func _caster() -> Node:
	return _player().get_node("SpellCaster")

func _pt() -> Node:
	return _main.get_node("PerkTreePanel")

func _near(a: float, b: float, tol := 0.001) -> bool:
	return absf(a - b) <= tol

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		printerr("check_skill_wheel: use -- --save-path=<pasta temporária>/ (nunca o save real)")
		quit(2)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_check_data()
	await _check_creation()
	_g("EventBus").toast_requested.connect(func(t: String) -> void: _toasts.append(t))
	_check_rules()
	_check_path()
	_check_ranks()
	await _check_keystones()
	await _check_inherited()
	await _check_save()
	await _check_screen()
	await _check_pad()
	await _check_bar()
	await _check_fit()
	_ps().reset_state()
	_g("GameAudio").stop_all()
	_g("SaveSystem").delete_save()
	_main.queue_free()
	await _wait(4)
	print("check_skill_wheel: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

# --- dados -----------------------------------------------------------------------

func _check_data() -> void:
	var ps := _ps()
	var nodes: Dictionary = ps.get_nodes()
	_check(nodes.size() > 480 and ps.all_class_ids().size() == 16, "roda carregada (%d nós)" % nodes.size())
	var bad: Array[String] = []
	var spells := {}
	for id: String in nodes:
		var n: Dictionary = nodes[id]
		var around: Array = ps.neighbors(id)
		if around.is_empty() or id in around:
			bad.append(id + " sem ligação")
		if around.size() != _unique(around).size():
			bad.append(id + " com ligação repetida")
		for key: String in n.get("effects", {}):
			if not ps.EFFECT_LABELS.has(key) and key not in FLAGS and not ps.FLAG_LABELS.has(key):
				bad.append("%s: efeito %s sem texto" % [id, key])
		if n.type == "active":
			if not _g("SpellDB").has_spell(n.spell) or spells.has(n.spell) or ps.max_rank(id) != 5 or ps.perk_cost(id) != 2:
				bad.append(id + " técnica inválida")
			spells[n.spell] = id
		elif n.get("effects", {}).is_empty():
			bad.append(id + " sem efeito")
		for pid: String in n.get("cooldown_perks", []):
			if not nodes[pid].effects.has("technique_cooldown_pct"):
				bad.append("%s: %s não encurta a recarga" % [id, pid])
	_check(bad.is_empty(), "dados válidos %s" % [bad.slice(0, 6)])
	for cls: String in ps.all_class_ids():
		_check(nodes[ps.start_of(cls)].origins == [cls], "origem de " + cls)
		# Compra tudo o que der, sem passar por outra origem.
		var have := {ps.start_of(cls): true}
		var spent := 0
		var grew := true
		while grew:
			grew = false
			for id: String in nodes:
				if have.has(id) or ps.kind(id) == "start" or spent < int(ps.ring_def(ps.ring_of(id)).points):
					continue
				if ps.neighbors(id).any(func(x: String) -> bool: return have.has(x)):
					have[id] = true
					spent += ps.perk_cost(id) * ps.max_rank(id)
					grew = true
		_check(have.size() == nodes.size() - 15, "%s alcança a roda toda (%d)" % [cls, have.size()])

func _unique(list: Array) -> Array:
	var seen := {}
	for x in list:
		seen[x] = true
	return seen.keys()

# --- criação ---------------------------------------------------------------------

func _check_creation() -> void:
	_g("SaveSystem").delete_save()
	_g("GameState").player_class = ""
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	await _wait(4)
	var panel: Node = null
	for c in _main.get_children():
		if c.has_method("chosen_origin"):
			panel = c
	_check(panel != null, "tela de criação")
	panel.set_distribution(_g("PlayerClassDB").archetype_profile("mage"))
	_check(panel.chosen_origin() == "mage", "sugere a origem mais parecida (%s)" % panel.chosen_origin())
	await _shot("w01_criacao.png")
	panel._origin.select(1 + _ps().all_class_ids().find("archer"))
	panel._refresh_origin()
	_check(panel.chosen_origin() == "archer" and not panel._origin_label.text.is_empty(), "outra origem à escolha")
	panel.confirm()
	await _wait(4)
	_unpause()
	_check(_ps().origin == "archer" and _ps().ranks == {"archer_start": 1}, "nasce na origem escolhida (%s)" % [_ps().ranks])

# --- regras ----------------------------------------------------------------------

func _check_rules() -> void:
	var ps := _ps()
	_check(ps.earned_points(1) == 0 and ps.earned_points(30) == 58 and ps.earned_points(61) == 120, "2 pontos por nível, centro no nível 61")
	ps.reset_state()
	_check(ps.available_perks().is_empty() and ps.set_origin("warrior"), "sem origem não há o que comprar")
	_check(_near(_st().get_mod("melee_damage_pct"), ps.get_perk("warrior_start").effects.melee_damage_pct), "a origem já vale (%s)" % _st().get_mod("melee_damage_pct"))
	ps.points = 400
	_check(not ps.available_perks().is_empty(), "vizinhos da origem à venda")
	_check(not ps.can_buy("heart") and not ps.can_buy("mage_m1") and not ps.can_buy("mage_start"), "longe, fechado e origem alheia não se compram")
	_check(ps.buy("warrior_m1") and not ps.set_origin("mage"), "com pontos gastos a origem não muda")
	# Anel fechado: vizinho comprado não basta.
	var gated := ""
	for id: String in ps.get_nodes():
		if ps.ring_of(id) == 2:
			for n: String in ps.neighbors(id):
				if ps.ring_of(n) == 1 and ps.kind(n) != "start":
					gated = id
					ps.ranks[n] = 1
					break
		if not gated.is_empty():
			break
	_check(ps.spent_points() < 10 and not ps.can_buy(gated) and ps.buy_block_reason(gated).contains("Fronteiras"), "anel 2 fechado: %s" % ps.buy_block_reason(gated))
	ps.ranks["fire_bolt"] = 5
	_check(ps.spent_points() >= 10 and ps.can_buy(gated), "10 pontos em qualquer lugar abrem o anel 2")
	# Segunda Origem.
	ps.ranks["key_origin"] = 1
	_check(ps.can_buy("druid_start") and ps.buy("druid_start"), "Segunda Origem abre outra classe")
	_check(not ps.can_buy("monk_start") and ps.is_connected_to_owned("druid_m1"), "só uma vez, e cresce de lá")
	ps.reset_tree()
	_check(ps.ranks == {"warrior_start": 1} and ps.spent_points() == 0, "o reset devolve tudo e mantém a origem")
	_check(ps.set_origin("monk") and ps.owned_starts() == ["monk_start"], "sem pontos gastos dá para nascer em outra")
	ps.reset_state()
	ps.set_origin("warrior")
	ps.points = 0
	_check(ps.states()["warrior_m1"] == "unlocked" and ps.states()["warrior_start"] == "maxed", "estados sem pontos")

func _check_path() -> void:
	var ps := _ps()
	ps.reset_state()
	ps.set_origin("mage")
	ps.points = 9
	var goal := ""
	for id: String in ps.get_nodes():
		if ps.kind(id) == "notable" and ps.ring_of(id) == 1 and ps.path_block_reason(id).is_empty() and ps.path_to(id).size() > 2:
			goal = id
			break
	var path: Array = ps.path_to(goal)
	_check(path.back() == goal and ps.path_cost(goal) > 2, "caminho até %s: %s" % [goal, path])
	var cost: int = ps.path_cost(goal)
	_check(ps.buy_path(goal) and ps.get_rank(goal) == 1 and ps.points == 9 - cost, "compra o caminho inteiro (custo %d, sobram %d, %s)" % [cost, ps.points, ps.ranks])
	_check(not ps.path_block_reason("heart").is_empty() and not ps.buy_path("heart"), "caminho que passa por anel fechado é recusado")
	for id: String in ps.get_nodes():
		if ps.kind(id) != "start" and ps.get_rank(id) == 0 and ps.path_to(id).is_empty():
			_check(false, "sem caminho até " + id)
			break
	_check(not ps.path_to("sorcerer_m1").has("sorcerer_start"), "o caminho não cruza origem alheia")
	# Anel fechado não faz a rota dar a volta na roda para juntar pontos.
	ps.reset_state()
	ps.set_origin("warrior")
	ps.points = 200
	ps.buy_path("warrior_n2")
	_check(not ps.ring_open(3) and ps.path_cost("warrior_execution") <= 12, "rota curta até um anel fechado (%d pontos)" % ps.path_cost("warrior_execution"))
	_check(not ps.path_block_reason("warrior_execution").is_empty() and not ps.buy_path("warrior_execution"), "e o botão diz que o anel está fechado")
	# Um talento do anel 3 ligado a um do 2: comprado o do 2, o alvo fica a um passo.
	ps.reset_state()
	ps.set_origin("warrior")
	ps.points = 200
	var gate := ""
	var goal3 := ""
	for id: String in ps.get_nodes():
		if ps.ring_of(id) != 2 or ps.path_cost(id) > 12:
			continue
		var inner: Array = ps.neighbors(id).filter(func(n: String) -> bool: return ps.ring_of(n) == 3)
		if not inner.is_empty():
			gate = id
			goal3 = inner[0]
			break
	for i in 40:
		var route: Array = ps.path_to(gate)
		if route.is_empty():
			break
		if ps.can_buy(route[0]):
			ps.buy(route[0])
		else:
			var filler: Array = ps.get_nodes().keys().filter(func(id: String) -> bool: return ps.ring_of(id) == 1 and ps.kind(id) != "start" and ps.can_buy(id))
			ps.buy(filler[0])
	_check(ps.get_rank(gate) > 0 and not ps.ring_open(3) and ps.path_to(goal3) == ([goal3] as Array[String]), "ao lado de um anel fechado, a rota é um passo (%s > %s, %d gastos)" % [gate, goal3, ps.spent_points()])

# --- rank das técnicas ------------------------------------------------------------

func _check_ranks() -> void:
	var ps := _ps()
	var caster := _caster()
	ps.reset_state()
	ps.set_origin("mage")
	var base: Dictionary = _g("SpellDB").get_spell("fire_bolt")
	_check(_near(ps.rank_power("fire_bolt"), 1.0), "sem talento a magia não muda")
	ps.ranks["fire_bolt"] = 5
	var want: float = 1.0 + float(ps.rank_scaling("fire_bolt").power_pct) * 4
	var sp: Dictionary = caster.ranked_spell("fire_bolt")
	_check(want > 1.2 and _near(sp.damage, base.damage * want, 0.01) and sp.cooldown < base.cooldown, "rank 5: dano ×%.2f" % want)
	var pure: Dictionary = ps.scale_spell({"damage": 20.0, "cooldown": 10.0, "duration": 8.0, "chance": 0.5,
		"heal": {"amount": 30.0, "pct": 0.8}, "self_buff": {"defense": 4.0, "damage_reduction_pct": 0.6, "move_speed_pct": -0.2}},
		{"power": 1.5, "duration": 1.25, "cooldown": 0.8})
	_check(_near(pure.damage, 30) and _near(pure.heal.amount, 45) and _near(pure.heal.pct, 1) and _near(pure.self_buff.damage_reduction_pct, 0.75) \
		and _near(pure.self_buff.move_speed_pct, -0.2) and _near(pure.duration, 10) and _near(pure.cooldown, 8) and _near(pure.chance, 0.5), "escala com tetos")
	# Todo rank vale mais que o anterior, inclusive com o que foi herdado.
	var worse: Array[String] = []
	for id: String in ps.get_nodes():
		if ps.kind(id) != "active":
			continue
		var spell: Dictionary = _g("SpellDB").get_spell(ps.get_perk(id).spell)
		for r in range(2, 6):
			var a: Dictionary = ps.spell_at(id, r - 1, spell)
			var b: Dictionary = ps.spell_at(id, r, spell)
			for key in ["damage", "heal", "dps", "stun", "radius"]:
				if a.get(key) is float and b.get(key) is float and b[key] < a[key] - 0.001:
					worse.append("%s.%s rank %d" % [id, key, r])
	_check(worse.is_empty(), "nenhum rank piora a técnica %s" % [worse.slice(0, 5)])
	# Corrente de Raios: os talentos vinculados zeram a recarga.
	ps.ranks["chain_lightning"] = 1
	for pid: String in ps.get_perk("chain_lightning").cooldown_perks:
		ps.ranks[pid] = 1
	_check(_near(caster.ranked_spell("chain_lightning").cooldown, 0.0), "Corrente de Raios sem recarga")
	_check(caster.ranked_spell("fire_bolt").cooldown > 0.0, "as outras magias mantêm a recarga")

# --- pedras-chave ------------------------------------------------------------------

func _only(perks: Dictionary) -> void:
	_ps().reset_state()
	_ps().set_origin("mage")
	_ps().ranks.merge(perks)
	_ps().apply_to_player()
	_ps().perks_changed.emit()

func _check_keystones() -> void:
	var st := _st()
	var caster := _caster()
	var db := _g("SpellDB")
	load("res://scripts/globals/debug_mode.gd").godmode = false
	st.level = 40
	# Técnica Pura.
	_only({})
	var bolt: float = caster.ranked_spell("fire_bolt").damage
	var spark: float = caster.ranked_spell("wind_spark").damage
	_only({"key_technique": 1})
	_check(_near(caster.ranked_spell("fire_bolt").damage, bolt * 1.25, 0.01), "Técnica Pura: habilidade +25%")
	_check(_near(caster.ranked_spell("wind_spark").damage, spark * 0.6, 0.01) and _near(st.basic_mult(), 0.6 * load("res://scripts/combat/rhythm.gd").basic_power(st.level)), "Técnica Pura: básico −40%")
	# Voz da Legião.
	_only({"key_legion": 1})
	st.add_timed_modifier({"crit_chance": -10.0}, 99.0)
	_only({})
	var plain: int = st.compute_damage(1000, "melee")
	_only({"key_legion": 1})
	_check(absi(st.compute_damage(1000, "melee") - roundi(plain * 0.7)) <= 1, "Voz da Legião: dano próprio −30%")
	_check(int(st.get_mod("ally_cap")) == 2, "Voz da Legião: +2 invocações")
	# Juramento de Ferro, medido num alvo.
	_only({})
	var hit0 := await _hit(100)
	_only({"key_oath": 1})
	var hit1 := await _hit(100)
	_check(absi(hit1 - hit0 - roundi(st.get_total_defense() * 0.5)) <= 1 and hit1 > hit0, "Juramento de Ferro: %d → %d com defesa %d" % [hit0, hit1, st.get_total_defense()])
	# Mente sobre Carne e Ressurreição.
	_only({"key_mind": 1})
	st.hp = 10
	st.heal(20)
	_check(st.hp == 20, "Mente sobre Carne: cura pela metade (%d)" % st.hp)
	_only({"key_rebirth": 1})
	var gear: Node = _player().get_node("ItemTriggers") if _player().has_node("ItemTriggers") else null
	_check(gear != null, "gatilhos do player")
	if gear:
		gear._combat = 0.0
		gear._sync()
		var calm: float = st.get_mod("healing_received_pct")
		gear._combat = 3.0
		gear._sync()
		_check(_near(calm, 0.0) and _near(st.get_mod("healing_received_pct"), -0.2), "Ressurreição: cura −20% só em combate")
		gear._combat = 0.0
		gear._sync()
	# Sangue por Poder.
	_only({})
	var full: int = st.max_hp
	_only({"key_blood": 1})
	_check(absi(st.max_hp - roundi(full * 0.85)) <= 1, "Sangue por Poder: vida máxima −15%% (%d → %d)" % [full, st.max_hp])
	st.hp = st.max_hp
	st.mana = 0
	_check(caster._cast_spell("fire_bolt") > 0.0 and st.hp < st.max_hp and st.mana <= 0.01, "Sangue por Poder: conjura com vida (%d/%d)" % [st.hp, st.max_hp])
	st.hp = 1
	_check(caster._cast_spell("fire_bolt") < 0.0 and st.hp == 1, "Sangue por Poder: nunca mata")
	_only({})
	st.hp = st.max_hp
	st.mana = 0
	_check(caster._cast_spell("fire_bolt") < 0.0 and st.hp == st.max_hp, "sem a pedra, falta de mana barra")
	# Elementos em Choque.
	_only({"key_elements": 1})
	caster._last_element = ""
	var fire: Dictionary = db.get_spell("fire_bolt")
	_check(_near(caster._clash("fire_bolt", fire, st).damage, fire.damage), "Elementos: a primeira sai normal")
	st.mana = st.max_mana
	caster._cast_spell("fire_bolt")
	_check(_near(caster._clash("fire_bolt", fire, st).damage, fire.damage * 0.85), "Elementos: repetir enfraquece")
	_check(_near(caster._clash("ice_lance", db.get_spell("ice_lance"), st).damage, db.get_spell("ice_lance").damage * 1.3), "Elementos: trocar fortalece")
	# Sexto Sentido.
	_only({})
	var cd: float = caster.ranked_spell("fire_bolt").cooldown
	_check(caster.open_slots() == 5, "cinco espaços sem a pedra")
	caster.set_slot(5, "fire_bolt")
	_check(caster.get_spell_id(5).is_empty(), "o sexto não aceita magia")
	_only({"key_sixth": 1, "fire_bolt": 1})
	_check(caster.open_slots() == 6 and _near(caster.ranked_spell("fire_bolt").cooldown, cd * 1.15), "Sexto Sentido: 6 espaços, recarga +15%")
	caster.set_slot(5, "fire_bolt")
	_check(caster.get_spell_id(5) == "fire_bolt" and InputMap.has_action("cast_6"), "sexto espaço em uso")
	_only({"fire_bolt": 1})
	_ps().sanitize_loadout()
	_check(caster.get_spell_id(5).is_empty(), "sem a pedra o sexto esvazia")
	# Reflexo Perfeito e os talentos de esquiva.
	var dodge := _player().get_node("Dodge")
	dodge._bonus = 1.0
	dodge._spent_at = -1
	var weak: int = dodge.boost(_player(), 100)
	_only({"key_reflex": 1})
	dodge._bonus = 1.0
	dodge._spent_at = -1
	_check(weak == 150 and dodge.boost(_player(), 100) == 200, "Reflexo Perfeito: golpe de 150 para 200")
	dodge.reset()
	_only({"f13_c1": 1})
	st.stamina = st.max_stamina
	_check(dodge.start(), "esquiva")
	_check(st.get_mod("move_speed_pct") >= 0.29 and st.get_mod("damage_reduction_pct") >= 0.24, "Passo do Vento vale depois da esquiva")
	await _wait(40)
	_only({})

## Dano de um golpe direto num alvo novo, sem crítico.
func _hit(damage: int) -> int:
	var target := Node2D.new()
	var life: Node = load("res://scripts/combat/stats.gd").new()
	life.name = "Stats"
	target.add_child(life)
	_main.add_child(target)
	life.max_hp = 9999
	life.hp = 9999
	load("res://scripts/combat/item_effects.gd").deal_hit(_player(), target, damage)
	var lost: int = 9999 - life.hp
	target.queue_free()
	await _wait(1)
	return lost

# --- o que as técnicas herdaram --------------------------------------------------------

func _check_inherited() -> void:
	var ps := _ps()
	var db := _g("SpellDB")
	var garden: Dictionary = db.get_spell("garden_of_light")
	_check(_near(ps.spell_at("garden_of_light", 5, garden).heal, 13) and ps.spell_at("garden_of_light", 2, garden).heal < 9, "Jardim de Luz cura mais nos ranks 3 e 5")
	var bones: Dictionary = ps.spell_at("raise_skeleton", 5, db.get_spell("raise_skeleton"))
	_check(int(bones.summon.count) == 2 and bones.summon.kind == "skeleton", "Erguer Esqueleto: dois no rank 5")
	_only({"radiant_wave": 3})
	var wave: Dictionary = _caster().ranked_spell("radiant_wave")
	_check(int(wave.waves) == 3 and _near(wave.echo, 0.5), "Onda Radiante com ecos")
	# Todas as técnicas com herança conjuram no rank 5 sem erro.
	var st := _st()
	for id: String in ps.get_nodes():
		if not ps.get_perk(id).has("rank_spell"):
			continue
		_only({id: 5})
		st.hp = st.max_hp
		st.mana = st.max_mana
		st.stamina = st.max_stamina
		_check(_caster()._cast_spell(ps.get_perk(id).spell) != -1.0 or _caster().weapon_block_reason(ps.get_perk(id).spell) != "", "conjura " + id)
		await _wait(20)
	_only({"barbarian_dash": 3})
	st.stamina = st.max_stamina
	await _wait(30)
	_caster()._cast_spell("barbarian_dash")
	await _wait(12)
	_check(st.get_mod("damage_reduction_pct") >= 0.19, "Arrancada protege no rank 3 (%s)" % st.get_mod("damage_reduction_pct"))
	_only({})

# --- save ----------------------------------------------------------------------------

func _check_save() -> void:
	var ps := _ps()
	var ss := _g("SaveSystem")
	_st().level = 12
	ps.reset_state()
	ps.set_origin("druid")
	ps.points = ps.earned_points(12)
	ps.buy("druid_m1")
	var ranks: Dictionary = ps.ranks.duplicate()
	_check(ranks.size() == 2 and ss.save_game(), "salva")
	ps.reset_state()
	_check(ss.load_game(), "carrega")
	await _wait(3)
	_check(ps.origin == "druid" and ps.ranks == ranks and ps.points == ps.earned_points(12) - 1, "origem, talentos e pontos voltam (%s, %d)" % [ps.ranks, ps.points])
	# Talento solto não entra, e o ponto dele volta.
	ps.deserialize({"origin": "druid", "ranks": {"druid_m1": 1, "heart": 1, "nada": 3}, "points": 0}, 12)
	_check(not ps.ranks.has("heart") and not ps.ranks.has("nada") and ps.points == ps.earned_points(12) - 1, "talento sem ligação é devolvido")
	# Save das árvores antigas.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ss.save_path))
	data.version = 8
	data.player.perks = {"ranks": {"m_fire_affinity": 3, "warrior_charge": 2}, "points": 1}
	var f := FileAccess.open(ss.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	_toasts.clear()
	_check(ss.load_game(), "save antigo carrega")
	await _wait(3)
	var arch: String = _g("PlayerClassDB").closest_archetype(_st().get_skills())
	_check(ps.origin == arch and ps.spent_points() == 0 and ps.points == ps.earned_points(12), "save antigo: origem pelas skills (%s) e pontos de volta (%d)" % [ps.origin, ps.points])
	_check(_toasts.any(func(t: String) -> bool: return t.contains("uma roda só")), "o jogador é avisado")
	_check(ss.save_game() and ss.load_game() and ss.last_load_notices.is_empty(), "o aviso não se repete")
	_unpause()

# --- tela ------------------------------------------------------------------------------

func _shot(file: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await _wait(24)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_shots.path_join(file))

func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = down
		root.push_input(ev)
	await _wait(2)

func _mouse(at: Vector2, click: bool) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	await _wait(1)
	if click:
		for down in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.position = at
			ev.global_position = at
			ev.pressed = down
			root.push_input(ev, true)
	await _wait(2)

func _at(id: String) -> Vector2:
	return _pt()._wheel.get_global_transform_with_canvas() * _pt()._wheel.screen_pos(id)

func _settle() -> void:
	for i in 240:
		if _pt()._wheel._pan.distance_to(_pt()._wheel._pan_target) < 0.6:
			return
		await process_frame

func _check_screen() -> void:
	var ps := _ps()
	var pt := _pt()
	ps.reset_state()
	ps.set_origin("mage")
	ps.points = 12
	_menu().open_tab("talents")
	pt.select_node("mage_start")
	await _wait(6)
	await _settle()
	var w: Control = pt._wheel
	_check(pt.selected() == "mage_start" and root.gui_get_focus_owner() == w, "abre na origem, com foco na roda")
	_check(w.node_at(w.screen_pos("mage_m1")) == "mage_m1", "acha o talento sob o ponto")
	await _shot("w02_origem.png")
	await _mouse(_at("mage_m1"), false)
	_check(w.shown() == "mage_m1" and w.selected == "mage_start" and pt._detail_name.text == ps.get_perk("mage_m1").name, "passar o mouse só mostra")
	await _mouse(_at("mage_m1"), true)
	_check(ps.get_rank("mage_m1") == 1 and pt.node_state("mage_m1") == "maxed", "clicar compra o vizinho")
	# Longe: o clique mostra o caminho e o botão compra tudo.
	var far := ""
	for id: String in ps.get_nodes():
		if ps.path_to(id).size() in [2, 3] and ps.path_block_reason(id).is_empty() and Rect2(40, 80, w.size.x - 80, w.size.y - 120).has_point(w.screen_pos(id)):
			far = id
			break
	_check(not far.is_empty(), "há caminho curto na tela")
	await _mouse(_at(far), true)
	_check(ps.get_rank(far) == 0 and w.selected == far and pt._buy_button.text.contains("caminho") and not pt._buy_button.disabled, "de longe, o botão oferece o caminho (%s)" % pt._buy_button.text)
	await _shot("w03_caminho.png")
	pt._buy_button.pressed.emit()
	await _wait(2)
	_check(ps.get_rank(far) == 1 and root.gui_get_focus_owner() == w, "o botão compra o caminho e devolve o foco")
	# Busca, filtro e zoom.
	pt.set_search("esquiva")
	await _wait(1)
	_check(w.matches.size() > 1 and w.matches.has("key_reflex") and not w.matches.has("fire_bolt"), "busca pelo efeito (%d achados)" % w.matches.size())
	pt._jump_to_next_match()
	var first: String = w.selected
	pt._jump_to_next_match()
	_check(w.matches.has(first) and w.selected != first, "Enter anda pelos achados")
	pt.set_search("")
	pt.set_filter_skill("archery")
	_check(w.matches.keys().all(func(id: String) -> bool: return ps.get_perk(id).skill == "archery") and not w.matches.is_empty(), "filtro por skill")
	pt.set_filter_skill("")
	_check(not w.searching and w.matches.is_empty(), "limpar a busca")
	w.toggle_overview()
	_check(_near(w.zoom, w.fit_zoom()), "visão geral")
	await _shot("w04_geral.png")
	w.toggle_overview()
	_check(_near(w.zoom, 1.0), "volta ao zoom normal")
	pt._go_to(2)
	await _settle()
	_check(w.selected == "heart" and w.screen_pos("heart").distance_to(w._view_center()) < 2.0, "Ir para o centro")
	await _shot("w05_centro.png")
	w.pan_by(Vector2(99999, 0))
	_check(w.screen_pos("heart").x < 2400.0, "o quadro não foge da tela")
	# Outra origem só antes do primeiro ponto.
	pt.select_node("monk_start")
	_check(pt._buy_button.disabled, "origem alheia travada")
	ps.reset_tree()
	pt.select_node("monk_start")
	_check(not pt._buy_button.disabled and pt.buy_selected() and ps.origin == "monk", "Nascer aqui")

func _check_pad() -> void:
	var ps := _ps()
	var pt := _pt()
	var w: Control = pt._wheel
	ps.reset_state()
	ps.set_origin("warrior")
	ps.points = 5
	pt.select_node("warrior_start")
	w.grab_focus()
	await _wait(2)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(w.selected != "warrior_start" and w.selected in ps.neighbors("warrior_start"), "D-pad vai ao talento ligado (%s)" % w.selected)
	await _pad(JOY_BUTTON_A)
	_check(ps.get_rank(w.selected) == 1, "A compra")
	print("  D-pad: percorrendo a roda")
	# De qualquer talento sai-se em alguma direção, e a roda toda é alcançável.
	var seen := {"heart": true}
	var queue := ["heart"]
	while not queue.is_empty():
		w.selected = queue.pop_back()
		for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var to: String = w.next_in(dir)
			if not to.is_empty() and not seen.has(to):
				seen[to] = true
				queue.append(to)
	var lost: Array = ps.get_nodes().keys().filter(func(id: String) -> bool: return not seen.has(id))
	_check(lost.is_empty(), "o D-pad chega a todos os talentos (faltam %d: %s)" % [lost.size(), lost.slice(0, 6)])
	pt.select_node("warrior_start")
	w.grab_focus()
	await _pad(JOY_BUTTON_B)
	_check(_menu().is_tab_open("talents") and root.gui_get_focus_owner() == pt._goto_opt, "B sai da roda para o topo")
	await _pad(JOY_BUTTON_Y)
	_check(not pt._filter_skill.is_empty(), "Y troca o filtro")
	pt.set_filter_skill("")

func _check_bar() -> void:
	var ps := _ps()
	var pt := _pt()
	var caster := _caster()
	_only({"fire_bolt": 2})
	caster.set_loadout(["", "", "", "", "", ""] as Array[String])
	pt.select_node("fire_bolt")
	await _wait(1)
	_check(pt._place_button.visible and pt._detail_body.text.contains("rank 3"), "técnica: detalhes e botão da barra")
	pt._place_button.pressed.emit()
	await _wait(2)
	_check(pt._place_spell == "fire_bolt" and root.gui_get_focus_owner().get_parent() == pt._slots_row, "escolher espaço")
	(pt._slots_row.get_child(3) as Button).pressed.emit()
	await _wait(2)
	_check(caster.get_spell_id(3) == "fire_bolt" and pt._place_spell.is_empty(), "magia no quarto espaço")
	_check(not pt._slots_row.get_child(5).visible, "sexto espaço escondido")
	_only({"key_sixth": 1, "fire_bolt": 1})
	_g("EventBus").loadout_changed.emit()
	await _wait(2)
	_check(pt._slots_row.get_child(5).visible, "sexto espaço aparece com o talento")
	ps.spell_needs_slot.emit("fire_bolt")
	await _wait(1)
	_check(pt._place_spell == "fire_bolt" and pt.tab_cancel() and pt._place_spell.is_empty(), "barra cheia pede o espaço, Esc cancela")

func _offscreen(n: Node, view: Rect2, out: Array) -> void:
	for c in n.get_children():
		if not (c is Control) or not (c as Control).is_visible_in_tree():
			continue
		if not view.grow(1.0).encloses((c as Control).get_global_rect()):
			out.append("%s %s" % [c.name, (c as Control).get_global_rect()])
		if not (c is ScrollContainer) and not (c as Control).clip_contents:
			_offscreen(c, view, out)

func _check_fit() -> void:
	var pt := _pt()
	await _wait(4)
	var out: Array = []
	_offscreen(_menu().get_page("talents"), Rect2(Vector2.ZERO, Vector2(1280, 720)), out)
	_check(out.is_empty(), "cabe em 1280×720 com seis espaços %s" % [out.slice(0, 4)])
	_check(pt._wheel.size.x > 700 and pt._wheel.size.y > 330, "a roda tem espaço (%s)" % pt._wheel.size)
	pt.select_node("key_blood")
	await _shot("w06_pedra.png")
	pt.select_node("chain_lightning")
	await _shot("w07_tecnica.png")
