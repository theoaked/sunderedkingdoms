extends "res://tools/check_reach.gd"
## Recursos, poções, invocações e defesas ativas (passos 2.1 a 2.5 do plano).
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_build.gd -- --save-path=<tmp>/

var S: Node
var R: GDScript
var A: GDScript

func _run() -> void:
	if _g("SaveSystem").is_default_path():
		quit(2)
		return
	R = load("res://scripts/combat/rhythm.gd")
	A = load("res://scripts/abilities/summon.gd")
	await _new_game("knight")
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
	_math()
	await _breath()
	await _potions()
	await _dread()
	await _allies()
	await _guards()
	_g("GameAudio").stop_all()
	_main.queue_free()
	await _wait(4)
	print("check_build: %d ok, %d falha(s)" % [_oks, _fails.size()])
	quit(0 if _fails.is_empty() else 1)

func _math() -> void:
	_check(R.basic_power(1) == 1.0 and R.technique_power(1, "melee") == 1.0, "nível 1: nada muda")
	_check(R.basic_power(50) < 0.7 and R.technique_power(50, "melee") > 1.5, "nível 50: técnica pesa mais")
	# Defesa: perto da conta antiga contra golpe forte, e nunca zera um fraco.
	S.level = 50
	var full: int = S.mitigate(1000)
	var d: float = S.get_total_defense() * 0.5
	_check(absf(1000 - full - d) <= d * 0.05 + 1.0, "defesa: golpe forte perde %d (%.0f)" % [1000 - full, d])
	for left in [10, 57, 300]:
		_check(absi(S.mitigate(S.past_defense(left)) - left) <= 1, "past_defense desfaz mitigate (%d)" % left)

func _gear() -> Node:
	return P.get_node("ItemTriggers") if P.has_node("ItemTriggers") else load("res://scripts/combat/item_triggers.gd").of(P)

func _breath() -> void:
	for lv in [1, 50]:
		S.level = lv
		S.refresh()
		S.stamina = S.max_stamina
		var e := await _wild("troll", Vector2i(1, 0))
		e.set_physics_process(false)
		e.stats.is_dead = false
		P.set_target_lock(e) if P.has_method("set_target_lock") else null
		Input.action_press("attack")
		var fell: bool = await _until(func() -> bool: return S.stamina < S.max_stamina * 0.15, 25.0)
		_check(fell, "nível %d: segurar o ataque esgota o vigor (%.0f de %.0f)" % [lv, S.stamina, S.max_stamina])
		Input.action_release("attack")
		await create_timer(0.3).timeout
		var gear := _gear()
		var deal: GDScript = load("res://scripts/combat/item_effects.gd")
		gear.begin_cast({"resource": "stamina", "damage": 10})
		var before: float = S.stamina
		deal.deal_hit(P, e, 5, {"impact": "arcane"})
		var once: float = S.stamina - before
		deal.deal_hit(P, e, 5, {"impact": "arcane"})
		_check(once >= 8.0, "nível %d: técnica devolve vigor (%.1f)" % [lv, once])
		_check(S.stamina - before < once * 1.5, "nível %d: uma vez por uso" % lv)
		e.queue_free()
		await _wait(3)

func _potions() -> void:
	var inv: Node = P.inventory
	inv._quick_ready_at = 0.0
	inv.add_item("health_potion", 3)
	S.hp = 1
	var i := -1
	for k in inv.slots.size():
		if inv.slots[k].get("item_id", "") == "health_potion":
			i = k
	_check(inv.use_item(i) and S.hp >= 1 + 60 + int(S.max_hp * 0.29), "poção cura 60 + 30%% (%d de %d)" % [S.hp, S.max_hp])
	var hp: int = S.hp
	S.hp = 1
	_check(not inv.use_item(i) and S.hp == 1 and inv.count_item("health_potion") == 2, "a segunda espera e não some")
	_check(inv.quick_cooldown() > 8.0 and inv.quick_cooldown() <= 10.0, "recarga de 8 a 10 s")
	S.hp = hp

func _dread() -> void:
	S.set_dread(5.0)
	S.hp = 1
	S.heal(100000)
	var room := int(S.max_hp * S.DREAD_BURST)
	_check(S.hp >= room, "chefe: a primeira leva passa")
	S.hp = 1
	S.heal(100)
	_check(S.hp <= 8, "chefe: depois a cura é curta (%d)" % S.hp)
	S.drink(100)
	_check(S.hp >= 100, "chefe: poção inteira")
	S._dread = 0.0
	S.hp = 1
	S.heal(100)
	_check(S.hp == 101, "sem chefe, cura inteira")

func _allies() -> void:
	S.level = 50
	S._recompute_max_stats()
	S.max_hp = 1000
	S.hp = S.max_hp
	var spell: Dictionary = _g("SpellDB").get_spell("summon_wolf")
	A.cast(P, spell, S, Vector2.RIGHT, P.global_position + Vector2(40, 0))
	await _wait(3)
	var wolf: Node2D = get_first_node_in_group("ally")
	_check(wolf != null and wolf.stats.max_hp < S.max_hp, "aliado tem menos vida que o dono")
	A.order = "attack"
	var strong: int = wolf._force()
	_check(A.guard_of(P) == null, "atacar: ninguém protege")
	P.spell_caster.set_order("guard")
	_check(wolf._force() < strong, "proteger: bate mais fraco")
	var whp: int = wolf.stats.hp
	S.take_damage(200, null)
	var lost: int = S.max_hp - S.hp
	_check(wolf.stats.hp < whp, "proteger: o aliado recebe parte")
	S.hp = S.max_hp
	P.spell_caster.set_order("attack")
	S.take_damage(200, null)
	_check(lost < (S.max_hp - S.hp) * 0.75, "proteger: o dono recebe menos (%d contra %d)" % [lost, S.max_hp - S.hp])
	P.spell_caster.set_order("guard")
	var saved: Dictionary = P.spell_caster.serialize()
	A.order = "attack"
	P.spell_caster.deserialize(saved)
	_check(A.order == "guard", "a ordem fica no save")
	A.order = "attack"
	A.dismiss_all(self)
	S.hp = S.max_hp

func _guards() -> void:
	S.clear_barriers()
	P.spell_caster._cast_buff(_g("SpellDB").get_spell("arcane_shield"), P, S)
	_check(S.barrier() > S.max_hp * 0.1, "Escudo Arcano vira barreira (%d)" % S.barrier())
	await _place(AT)
	var sp: Dictionary = _g("SpellDB").get_spell("archer_snare_trap")
	load(sp.script).cast(P, sp, S, Vector2.RIGHT, P.global_position + Vector2(64, 0))
	await _until(func() -> bool: return not P.is_dashing() and not P.is_moving())
	await _wait(3)
	_check(P.get_cell() == AT - Vector2i(2, 0), "laço: recua dois tiles (%s)" % [P.get_cell() - AT])
	var trap: Node2D = get_first_node_in_group("v9_trap")
	_check(trap != null and G.world_to_cell(trap.global_position) == AT, "laço: fica onde se estava")
	_check(S.get_mod("damage_reduction_pct") >= 0.4, "laço: menos dano por 3 s")
