extends Node
## Habilidade: TRANSMUTAÇÃO temporária (v9, Agente T2). Magia
## `"type": "ability"`, `"script": "res://scripts/abilities/transmutation.gd"`
## e o bloco `form`:
##
##   "form": {"id": "wolf", "name": "Forma de Lobo", "mob": "wolf",
##            "tint": [r,g,b,a], "scale": 1.0, "duration": 20,
##            "mods": {"move_speed_pct": 0.35, ...},
##            "attack": {"kind": "bite"|"shot", "every": 0.9, "damage": 14,
##                       "range": 240, "fx": "ice_lance", "element": "ice"},
##            "aura": {"every": 1.0, "radius": 64, "dps": 6, "element": "fire"}}
##
## `"mob": "target"` = vira o inimigo mirado (mira travada ou o mais perto
## da mira, até `range`) e HERDA dele: ataque (mob `ranged` → dispara o
## projétil dele; melee → mordida/golpe nos vizinhos) e passiva (defesa do
## mob → `defense`; golem/troll/yeti → pele de pedra `damage_reduction_pct`;
## espectro/horror → `dodge_chance`; mob de fogo/lava → aura de queimadura).
##
## Os `mods` entram como buff temporário do Stats (`add_timed_modifier`,
## expiram sozinhos); o visual usa `CharacterVisual.morph()` (sheet do mob +
## tint/escala; sem gerar arte) e volta com `unmorph()` no fim. Lançar de
## novo durante a forma é recusado (mana devolvida).
##
## v10 (pedido do usuário): a forma NÃO ataca sozinha. `attack` e `aura`
## continuam nos dados (o que o mob "herdaria"), mas viram bônus nos golpes
## do próprio jogador (`auto_to_mods`): mordida/golpe → dano corpo a corpo,
## disparo → dano à distância e mágico, aura → dano mágico e corpo a corpo.
##
## PODERES (blocos opcionais da forma): só reagem ao que o jogador faz ou sofre.
##  - `charge` {steps, bonus, stun}: depois de `steps` passos sem parar, o golpe
##    básico corpo a corpo bate `bonus` a mais e atordoa;
##  - `leap` {tiles, bonus, gap}: o golpe básico corpo a corpo salta até quem está
##    a até `tiles` passos na mira, uma vez a cada `gap` s (`pounce`);
##  - `venom` {chance, dps, duration}: acertos envenenam (ability_effects.gd);
##  - `grasp` {radius, time, gap}: ao surgir, e quando apanha de perto, prende
##    quem está em volta, uma vez a cada `gap` s. Não causa dano.

const RootGrip := preload("res://scripts/vfx/root_grip.gd")
const U := preload("res://scripts/abilities/arcane_util.gd")
const SELF_PATH := "res://scripts/abilities/transmutation.gd"

var form: Dictionary = {}
var spell: Dictionary = {}
var time_left := 0.0
## Tempo que falta nos mods do Stats (independente de `time_left`, para o
## `end()` antecipado anular exatamente o que sobrou).
var mods_left := 0.0
var mob_id := ""
## Segundos desde o início (desfazer só depois de MIN_TOGGLE_AGE, senão
## segurar o botão do ataque padrão transformaria e desfaria na sequência).
var age := 0.0
const MIN_TOGGLE_AGE := 0.4
## Parado por mais que isto (s), a investida perde o embalo.
const REST := 0.6
## Só salta em quem está a até este ângulo da mira.
const LEAP_CONE := deg_to_rad(40.0)
var _cell := Vector2i.ZERO
var _steps := 0
var _still := 0.0
var _wait := 0.0
## Quadro em que o golpe forte saiu: vale para todos os que ele acertar.
var _charged_at := -1
var _leapt_at := -1

static func cast(caster: Node, p_spell: Dictionary, stats: Node, _dir: Vector2, target: Vector2) -> void:
	var f: Dictionary = p_spell.get("form", {})
	if f.is_empty() or not (caster is Node2D):
		return
	# v10: a MESMA forma de novo desfaz (SpellCaster → `toggle_off`, sem
	# custo nem recarga); OUTRA forma substitui a atual.
	var current := active_on(caster)
	if current != null:
		if same_form(current, p_spell):
			U.refund(caster, stats, p_spell)
			return
		current.call("end", true)
	f = f.duplicate(true)
	var mob := String(f.get("mob", ""))
	if mob == "target":
		var t := U.pick_target(caster as Node2D, target, float(p_spell.get("range", 260.0)))
		if t == null or String(t.get("enemy_id")).is_empty():
			U.refund(caster, stats, p_spell)
			U.toast(Lang.t("Nenhum inimigo para imitar."))
			return
		f = inherit_from_mob(f, String(t.get("enemy_id")))
	var node: Node = load(SELF_PATH).new()
	node.name = "Transmutation"
	caster.add_child(node)
	node.call("start", f, p_spell, stats)

## Usada pelo SpellCaster antes da recarga/custo: se `spell` é a forma
## ativa, desfaz e devolve true (o lançamento vira "destransformar").
static func toggle_off(caster: Node, spell: Dictionary) -> bool:
	var n := active_on(caster)
	if n == null or not same_form(n, spell) or float(n.get("age")) < MIN_TOGGLE_AGE:
		return false
	n.call("end")
	U.toast(Lang.t("Transformação desfeita."))
	return true

static func same_form(n: Node, spell: Dictionary) -> bool:
	return String((n.get("spell") as Dictionary).get("name", "")) == String(spell.get("name", "?"))

## Forma ativa no `who` (nó "Transmutation") ou null.
static func active_on(who: Node) -> Node:
	var n := who.get_node_or_null("Transmutation")
	return n if n != null and not n.is_queued_for_deletion() else null

## Completa a forma com o que herda do mob (ver topo). Público para testes.
static func inherit_from_mob(f: Dictionary, mob: String) -> Dictionary:
	var md: Dictionary = MobDB.get_mob(mob)
	f["mob"] = mob
	f["name"] = Lang.t("Forma de %s") % String(md.get("name", mob))
	var mods: Dictionary = f.get("mods", {}).duplicate()
	var def := int(md.get("defense", 0))
	if def > 0:
		mods["defense"] = float(mods.get("defense", 0.0)) + ceilf(def * 0.8) + 2.0
	var low := mob.to_lower()
	if low.contains("golem") or low.contains("troll") or low.contains("yeti") or low.contains("treant"):
		mods["damage_reduction_pct"] = float(mods.get("damage_reduction_pct", 0.0)) + 0.25
		f["passive_name"] = Lang.t("Pele de Pedra")
	elif low.contains("wraith") or low.contains("horror") or low.contains("bat"):
		mods["dodge_chance"] = float(mods.get("dodge_chance", 0.0)) + 0.25
		f["passive_name"] = Lang.t("Corpo Etéreo")
	elif low.contains("wolf") or low.contains("hound") or low.contains("jackal") or low.contains("boar"):
		mods["move_speed_pct"] = float(mods.get("move_speed_pct", 0.0)) + 0.25
		f["passive_name"] = Lang.t("Pernas Ligeiras")
	else:
		mods["max_hp"] = float(mods.get("max_hp", 0.0)) + 20.0
		f["passive_name"] = Lang.t("Vigor do Monstro")
	if low.contains("lava") or low.contains("magma") or low.contains("ember") or low.contains("hellhound") or low.contains("ash"):
		f["aura"] = {"every": 1.0, "radius": 64, "dps": 5, "element": "fire"}
	f["mods"] = mods
	var ranged: Dictionary = md.get("ranged", {})
	var base_dmg := clampf(float(md.get("attack_damage", 8)), 6.0, 30.0)
	if not ranged.is_empty():
		f["attack"] = {"kind": "shot", "every": maxf(0.8, float(md.get("attack_cooldown", 1.4))),
			"damage": base_dmg, "range": float(ranged.get("projectile_range", 280.0)),
			"speed": float(ranged.get("projectile_speed", 260.0)), "fx": String(ranged.get("fx", "dark_bolt")),
			"color": ranged.get("color", [0.7, 0.5, 1.0])}
	else:
		f["attack"] = {"kind": "bite", "every": maxf(0.7, float(md.get("attack_cooldown", 1.2))), "damage": base_dmg}
	return f

func start(f: Dictionary, p_spell: Dictionary, stats: Node) -> void:
	form = f
	spell = p_spell
	mob_id = String(f.get("mob", ""))
	time_left = float(f.get("duration", 15.0)) * (1.0 + float(stats.call("get_mod", "form_duration_pct")))
	f["mods"] = auto_to_mods(f)
	var mods: Dictionary = f["mods"]
	if not mods.is_empty():
		stats.call("add_timed_modifier", mods, time_left)
		mods_left = time_left
	var vis := get_parent().get_node_or_null("Visual")
	if vis and vis.has_method("morph"):
		vis.call("morph", mob_id, U.color_of(f.get("tint", []), Color.WHITE), float(f.get("scale", 1.0)))
	U.spawn_fx(String(f.get("fx", "transmute_burst")), (get_parent() as Node2D).global_position, {"target": get_parent()})
	_cell = Grid.cell_of(get_parent())
	if f.has("grasp"):
		stats.connect("damaged", _on_damaged)
		_grasp()
	var extra := String(f.get("passive_name", ""))
	U.toast("%s (%ds)%s" % [String(f.get("name", Lang.t("Transmutação"))), int(time_left), (" — " + extra) if not extra.is_empty() else ""])

## Mods da forma + o bônus que substitui o ataque/aura automáticos (ver topo).
## Força do ataque herdado: dano base 6..30 → +15%..+40%.
static func auto_to_mods(f: Dictionary) -> Dictionary:
	var mods: Dictionary = f.get("mods", {}).duplicate()
	var atk: Dictionary = f.get("attack", {})
	if not atk.is_empty():
		var pct := clampf(0.15 + (float(atk.get("damage", 10)) - 6.0) / 24.0 * 0.25, 0.15, 0.4)
		if String(atk.get("kind", "bite")) == "bite":
			_add(mods, "melee_damage_pct", pct)
		else:
			_add(mods, "ranged_damage_pct", pct)
			_add(mods, "magic_damage_pct", pct)
	var aura: Dictionary = f.get("aura", {})
	if not aura.is_empty():
		var apct := clampf(float(aura.get("dps", 5)) * 0.03, 0.1, 0.3)
		_add(mods, "magic_damage_pct", apct)
		_add(mods, "melee_damage_pct", apct)
	return mods

static func _add(mods: Dictionary, key: String, v: float) -> void:
	mods[key] = float(mods.get(key, 0.0)) + v

func _process(delta: float) -> void:
	time_left -= delta
	mods_left -= delta
	age += delta
	_wait = maxf(0.0, _wait - delta)
	if time_left <= 0.0:
		end()
		return
	var me := get_parent() as Node2D
	var st := me.get_node_or_null("Stats") if me else null
	if st == null or bool(st.get("is_dead")):
		end()
		return
	if form.has("charge"):
		_gain_pace(me, delta)

# --- Poderes da forma -------------------------------------------------------------

static func _body() -> GDScript:
	return load("res://scripts/abilities/ability_util.gd")

func _gain_pace(me: Node2D, delta: float) -> void:
	var cell := Grid.cell_of(me)
	if cell == _cell:
		_still += delta
		if _still > REST:
			_steps = 0
		return
	var way := Vector2(cell - _cell)
	_cell = cell
	_still = 0.0
	_steps += 1
	if charging():
		U.spawn_fx("dash_dust", me.global_position, {"dir": -way})

## Embalado: o próximo golpe é uma investida.
func charging() -> bool:
	return form.has("charge") and _steps >= int(form.charge.steps)

## Golpe básico corpo a corpo do dono em `target` (ItemEffects.deal_hit).
func strike(target: Node, damage: int) -> int:
	var frame := Engine.get_physics_frames()
	var force := 1.0
	if charging():
		_steps = 0
		_charged_at = frame
	if _charged_at == frame:
		force += float(form.charge.bonus)
		_body().stun(target, float(form.charge.stun))
		if target is Node2D:
			U.spawn_fx("charge_impact", (target as Node2D).global_position)
	if _leapt_at == frame:
		force += float(form.leap.bonus)
	return roundi(damage * force)

## Bloco de acerto do veneno, no formato dos itens. {} = a forma não tem.
func venom() -> Dictionary:
	var v: Dictionary = form.get("venom", {})
	if v.is_empty():
		return {}
	var st := get_parent().get_node("Stats")
	return {"type": "on_hit", "kind": "burn", "element": "poison", "chance": float(v.chance),
		"dps": float(v.dps) * U.skill_mult(st, U.spell_skill(spell)), "duration": float(v.duration)}

## A forma de `who` salta agora sobre `enemy`?
static func can_pounce(who: Node2D, enemy: Node2D) -> bool:
	var n := active_on(who)
	return n != null and n.form.has("leap") and n._wait <= 0.0 and _landing(who, enemy, int(n.form.leap.tiles)) != Grid.cell_of(who)

## Salta até o inimigo mais perto na direção `aim`. Devolve a direção do golpe
## (ZERO = não saltou: ninguém ao alcance, ou já há alguém ao lado).
static func pounce(who: Node2D, aim: Vector2) -> Vector2:
	var n := active_on(who)
	if n == null or not n.form.has("leap") or n._wait > 0.0:
		return Vector2.ZERO
	var prey: Node2D = null
	for e: Node2D in U.enemies_near(who.get_tree(), who.global_position, (float(n.form.leap.tiles) + 1.5) * Grid.TILE):
		if Enemy.node_is_calm(e) or absf(aim.angle_to(e.global_position - who.global_position)) > LEAP_CONE:
			continue
		if Grid.cell_distance(Grid.cell_of(who), Grid.cell_of(e)) <= 1:
			return Vector2.ZERO
		if prey == null and can_pounce(who, e):
			prey = e
	if prey == null:
		return Vector2.ZERO
	var from := who.global_position
	var land := _landing(who, prey, int(n.form.leap.tiles))
	var visual := who.get_node_or_null("Visual")
	if visual and visual.has_method("leave_echoes"):
		visual.leave_echoes(from, Grid.cell_to_world(land), U.color_of(n.spell.get("color", [])))
	U.spawn_fx("dash_dust", from, {"dir": from - prey.global_position})
	_body().move_to_cell(who, land)
	n._wait = float(n.form.leap.gap)
	n._leapt_at = Engine.get_physics_frames()
	return prey.global_position - who.global_position

## Célula livre ao lado de `enemy`, a mais perto de quem salta. A própria
## célula = longe demais, perto demais, sem vista ou sem lugar.
static func _landing(who: Node2D, enemy: Node2D, tiles: int) -> Vector2i:
	var here := Grid.cell_of(who)
	var at := Grid.cell_of(enemy)
	var far := Grid.cell_distance(here, at)
	if far < 2 or far > tiles or not Grid.has_line_of_sight(here, at):
		return here
	var best := here
	var best_d := INF
	for d: Vector2i in Grid.DIRS8:
		var c := at + d
		var gap := Vector2(c - here).length()
		if gap < best_d and Grid.can_enter(c, who) and Grid.has_line_of_sight(here, c):
			best = c
			best_d = gap
	return best

func _on_damaged(_amount: int, source: Node) -> void:
	if _wait <= 0.0 and is_instance_valid(source) and source.is_in_group("enemy") \
			and Grid.cell_distance(Grid.cell_of(get_parent()), Grid.cell_of(source)) <= 1:
		_grasp()

func _grasp() -> void:
	var me := get_parent() as Node2D
	_wait = float(form.grasp.gap)
	U.spawn_fx("nature_burst", me.global_position, {"radius": float(form.grasp.radius)})
	for e: Node2D in U.enemies_near(me.get_tree(), me.global_position, float(form.grasp.radius)):
		if Enemy.node_is_calm(e) or not e.has_method("apply_slow"):
			continue
		e.apply_slow(0.05, float(form.grasp.time))
		RootGrip.start(e, float(form.grasp.time))

## Fim da forma: visual volta. Os mods do Stats expiram sozinhos com a
## mesma duração; se a forma acabar antes (morte, `end()` direto), um buff
## com os valores negados pelo tempo que faltava anula o resto (API pública
## do Stats, sem mexer na lista interna).
## `swapping` = outra forma vai entrar logo em seguida (sem desfazer o
## visual nem o clarão, que a forma nova refaz).
func end(swapping: bool = false) -> void:
	if is_queued_for_deletion():
		return
	var st := get_parent().get_node_or_null("Stats") if get_parent() else null
	var mods: Dictionary = form.get("mods", {})
	if st and mods_left > 0.05 and not mods.is_empty():
		var neg := {}
		for k in mods.keys():
			neg[k] = -float(mods[k])
		st.call("add_timed_modifier", neg, mods_left)
	time_left = 0.0
	mods_left = 0.0
	if st and st.is_connected("damaged", _on_damaged):
		st.disconnect("damaged", _on_damaged)
	var vis := get_parent().get_node_or_null("Visual") if get_parent() else null
	if vis and vis.has_method("unmorph") and not swapping:
		vis.call("unmorph")
	if get_parent() is Node2D and not swapping:
		U.spawn_fx("transmute_burst", (get_parent() as Node2D).global_position, {"target": get_parent()})
	# Sai do nome "Transmutation" já: a forma nova (mesmo frame) usa o nome.
	name = "TransmutationOld"
	queue_free()
