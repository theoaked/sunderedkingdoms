extends RefCounted
## Habilidade: INVOCAÇÃO (v9, Agente T2). Magia `"type": "ability"` com
## `"script": "res://scripts/abilities/summon.gd"` e o bloco `summon`:
##
##   "summon": {"kind": "skeleton", "mob": "skeleton", "name": "Esqueleto", "count": 1,
##              "hp": 60, "damage": 8, "attack_cooldown": 1.2, "speed": 120,
##              "duration": 90, "tint": [r,g,b,a], "scale": 1.0, "defense": 2,
##              "ranged": {...}?, "element": "shadow"?, "static": false,
##              "pulse": {...}?, "draw": "totem"|"blade"?, "limit": 1}
##
## Números finais (aliado em ally.gd):
##   vida    = hp / 100 × HP_SHARE × vida máxima do dono × (1 + summon_power)
##   dano    = (damage + 0,25 × poder mágico) × skill_mult × (1 + summon_power / 2) × DAMAGE_SCALE
##
## ORDEM (`order`, escolhida no menu de talentos e guardada no save):
##   "attack"  dano inteiro; cada um por si;
##   "guard"   GUARD_DAMAGE do dano, e o aliado mais perto recebe GUARD_SHARE
##             de cada golpe que o dono levar (arcane_hooks.gd).
## (QA v9: eram 0,10 e 0,06 por nível — somado à skill, que já sobe 1 ponto
## por nível, as invocações cresciam ao quadrado e um druida/necromante nv 50
## tinha 3–4× o dano de um mago; teto geral 10 → 4 aliados; poder mágico 0,5 → 0,25.)
##   duração = duration × (1 + summon_duration_pct)
## Limite simultâneo POR MAGIA = `limit` (padrão = `count`) + mod
## `summon_limit` (passivos); teto geral `MAX_ALLIES` + mod `ally_cap`. Passou do limite: o
## aliado mais antigo daquele tipo some. Mod `summon_extra` (passivos de
## "habilidades extras"): +1 aliado a cada lançamento acima do `count`.

const ALLY_SCRIPT := preload("res://scripts/allies/ally.gd")
const U := preload("res://scripts/abilities/arcane_util.gd")
const MAX_ALLIES := 4
const HP_SHARE := 0.32
const DAMAGE_SCALE := 0.54
const GUARD_DAMAGE := 0.5
const GUARD_SHARE := 0.35
const GUARD_RANGE := 160.0
const ORDERS := ["attack", "guard"]

static var order := "attack"

const GEAR_SCALE := 0.25

static func cast(caster: Node, spell: Dictionary, stats: Node, _dir: Vector2, target: Vector2) -> void:
	var def: Dictionary = spell.get("summon", {})
	if def.is_empty() or not (caster is Node2D):
		return
	var kind := String(def.get("kind", spell.get("name", "ally")))
	var count := int(def.get("count", 1)) + int(_mod(stats, "summon_extra")) * int(def.get("extra_per_rank", 0))
	var limit := int(def.get("limit", def.get("count", 1))) + int(_mod(stats, "summon_limit"))
	var built := build_def(caster, spell, stats)
	built["kind"] = kind
	var parent := U.world_parent(caster.get_tree())
	var spawned := 0
	for i in count:
		_enforce_limit(caster.get_tree(), kind, limit - 1, MAX_ALLIES + int(_mod(stats, "ally_cap")))
		var ally: Node2D = ALLY_SCRIPT.new()
		ally.call("setup", built, caster)
		var base_cell := Grid.world_to_cell(target if bool(def.get("at_aim", false)) else (caster as Node2D).global_position)
		var c: Vector2i = Grid.nearest_free(base_cell + Vector2i(i % 2 * 2 - 1, int(i / 2.0)), ally, 6)
		ally.global_position = Grid.cell_to_world(c)
		parent.add_child(ally)
		U.spawn_fx(String(def.get("fx", "summon_rise")), ally.global_position)
		spawned += 1
	if spawned > 0:
		U.toast(Lang.t("%s invocado%s") % [String(def.get("name", Lang.t("Aliado"))), "s" if spawned > 1 else ""])

## Números finais do aliado (ver topo). Público para testes/UI.
static func build_def(caster: Node, spell: Dictionary, stats: Node) -> Dictionary:
	var def: Dictionary = spell.get("summon", {}).duplicate(true)
	var lv := int(stats.get("level")) if stats and stats.get("level") != null else 1
	var power := _mod(stats, "summon_power")
	var scale := U.skill_mult(stats, U.spell_skill(spell)) * (1.0 + power * 0.5) * DAMAGE_SCALE
	var owner_hp := float(stats.get("max_hp")) if stats else 100.0
	def["hp"] = maxi(1, roundi(float(def.get("hp", 50)) / 100.0 * HP_SHARE * owner_hp * (1.0 + power)))
	var base_dmg := float(def.get("damage", 6)) + GEAR_SCALE * U.magic_power(caster)
	def["damage"] = maxi(1, roundi(base_dmg * scale))
	def["duration"] = float(def.get("duration", 60.0)) * (1.0 + _mod(stats, "summon_duration_pct"))
	def["defense"] = int(def.get("defense", 0)) + int(_mod(stats, "summon_defense"))
	if def.has("pulse"):
		var p: Dictionary = def["pulse"]
		if p.has("amount"):
			p["amount"] = maxi(1, int(round(float(p["amount"]) * scale * (1.0 + 0.05 * (lv - 1)))))
	return def

## Aliados vivos de um tipo (id da magia), do mais antigo ao mais novo.
static func allies_of(tree: SceneTree, kind: String) -> Array:
	var out: Array = []
	for a in tree.get_nodes_in_group("ally"):
		if is_instance_valid(a) and String(a.get("ally_kind")) == kind and not a.is_queued_for_deletion():
			out.append(a)
	return out

## Deixa no máximo `keep` aliados do tipo (dispensa os mais antigos) e o
## total geral abaixo de `cap`.
static func _enforce_limit(tree: SceneTree, kind: String, keep: int, cap := MAX_ALLIES) -> void:
	var mine := allies_of(tree, kind)
	while mine.size() > maxi(0, keep):
		var old: Node = mine.pop_front()
		old.call("dismiss")
	var all: Array = []
	for a in tree.get_nodes_in_group("ally"):
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			all.append(a)
	while all.size() >= cap:
		var o: Node = all.pop_front()
		o.call("dismiss")

## Quem fica na frente do dono: o aliado vivo mais perto, se a ordem é proteger.
static func guard_of(owner_node: Node2D) -> Node2D:
	if order != "guard" or owner_node == null:
		return null
	var best: Node2D = null
	for a: Node in owner_node.get_tree().get_nodes_in_group("ally"):
		if a is Node2D and a.has_method("is_alive") and a.call("is_alive") and not a.get("is_static"):
			var d := (a as Node2D).global_position.distance_to(owner_node.global_position)
			if d <= GUARD_RANGE and (best == null or d < best.global_position.distance_to(owner_node.global_position)):
				best = a
	return best

## Dispensa todos os aliados (troca de mapa, morte do player).
static func dismiss_all(tree: SceneTree) -> void:
	for a in tree.get_nodes_in_group("ally"):
		if is_instance_valid(a) and a.has_method("dismiss"):
			a.call("dismiss")

static func _mod(stats: Node, key: String) -> float:
	return float(stats.call("get_mod", key)) if stats and stats.has_method("get_mod") else 0.0
