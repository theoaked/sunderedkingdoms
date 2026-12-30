extends RefCounted
## Golpe que atravessa o inimigo depois de uma ESQUIVA PERFEITA (Dodge).
##
##  - Fora da janela do bônus: golpe comum no arco à frente (strike.gd), sem os
##    efeitos extras.
##  - Na janela: some de onde está e aparece do outro lado do inimigo mirado, a
##    até `tiles` tiles e com linha de visão. Corta todos no caminho, com o
##    bônus da esquiva, e aplica `bleed` {dps, duration} e `burn` {element, dps,
##    duration}. `mark_back`: o próximo Golpe pelas Costas conta como pelas
##    costas por tantos segundos.
##
## Quem tem a habilidade não precisa apertar o botão dela: na janela, o golpe
## padrão corpo a corpo já sai assim (SpellCaster.cast_follow_up).
##
## A magia leva `"after_perfect": true`: a esquiva perfeita zera a recarga, o
## custo some na janela (SpellCaster) e o slot acende (SpellBar).

const U := preload("res://scripts/abilities/ability_util.gd")
const Strike := preload("res://scripts/abilities/strike.gd")
const Dodge := preload("res://scripts/player/dodge.gd")
## Quem está a até isto da linha do corte (px) é atingido.
const WIDTH := 0.7 * U.TILE

static func cast(caster: Node, spell: Dictionary, stats: Stats, dir: Vector2, target: Vector2) -> void:
	var body := caster as Node2D
	var enemy := _pick(body, spell, target) if Dodge.ready(caster) else null
	var land := _landing(body, enemy) if enemy else Grid.cell_of(body)
	if land == Grid.cell_of(body):
		var plain := spell.duplicate()
		plain.erase("bleed")
		plain.erase("burn")
		Strike.cast(caster, plain, stats, dir, target)
		return
	var from := body.global_position
	var to := Grid.cell_to_world(land)
	var victims := _on_path(body, from, to)
	if not enemy in victims:
		victims.append(enemy)
	var tint := VFX.color_of(spell.get("color", [1.0, 1.0, 1.0, 1.0]))
	var visual := caster.get_node_or_null("Visual")
	if visual and visual.has_method("leave_echoes"):
		visual.leave_echoes(from, to, tint)
	U.move_to_cell(body, land)
	U.play(caster, "play_attack", to - from)
	var gear := ItemTriggers.of(caster)
	if gear:
		gear.on_dash(false)
	var burn: Dictionary = spell.get("burn", {})
	for e in victims:
		# O golpe leve em preparação era para quem estava do outro lado.
		if e.get("swing") != null:
			e.swing.shake(body)
		VFX.spawn("ambush_strike", e.global_position)
		Strike._apply(caster, spell, stats, e, 1.0)
		if not burn.is_empty() and is_instance_valid(e) and not e.get_node("Stats").is_dead:
			ItemEffects.apply_burn(e, String(burn.element), float(burn.dps) * U.power(stats, spell), float(burn.duration))
	var back := float(spell.get("mark_back", 0.0))
	if back > 0.0:
		U.set_flag(caster, "v9_backstab", back)

## Há alguém para atravessar agora?
static func can_cross(caster: Node, spell: Dictionary, target: Vector2) -> bool:
	return Dodge.ready(caster) and _pick(caster as Node2D, spell, target) != null

## `enemy` está ao alcance, à vista e com lugar livre do outro lado?
static func reaches(body: Node2D, spell: Dictionary, enemy: Node2D) -> bool:
	var here := Grid.cell_of(body)
	return body.global_position.distance_to(enemy.global_position) <= _reach(spell) \
		and Grid.has_line_of_sight(here, Grid.cell_of(enemy)) and _landing(body, enemy) != here

static func _reach(spell: Dictionary) -> float:
	return (float(spell.get("tiles", 5)) + 0.5) * U.TILE

## O inimigo mais perto da mira; se a mira não aponta para ninguém ao alcance,
## o mais perto do personagem (quem esquiva nem sempre olha para o alvo).
static func _pick(body: Node2D, spell: Dictionary, target: Vector2) -> Node2D:
	var best: Node2D = null
	var best_score := INF
	for e in U.enemies_in_radius(body.get_tree(), body.global_position, _reach(spell)):
		if Enemy.node_is_calm(e) or not reaches(body, spell, e):
			continue
		var aim := e.global_position.distance_to(target)
		var score := aim if aim <= 1.5 * U.TILE else 1000.0 + e.global_position.distance_to(body.global_position)
		if score < best_score:
			best = e
			best_score = score
	return best

## Célula livre do outro lado de `enemy`: a de trás ou, se não der, a vizinha
## mais longe de quem atravessa. A própria célula = não há.
static func _landing(body: Node2D, enemy: Node2D) -> Vector2i:
	var start := Grid.cell_of(body)
	var at := Grid.cell_of(enemy)
	var way := Vector2(at - start)
	var best := start
	var best_score := 0.0
	for d: Vector2i in Grid.DIRS8_RING:
		var c := at + d
		# Só o lado de lá: atravessar é passar pelo inimigo.
		var score := Vector2(d).normalized().dot(way.normalized())
		if score > maxf(best_score, 0.3) and Grid.can_enter(c, body) and Grid.has_line_of_sight(at, c):
			best = c
			best_score = score
	return best

static func _on_path(body: Node2D, from: Vector2, to: Vector2) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in U.enemies_in_radius(body.get_tree(), (from + to) * 0.5, from.distance_to(to) * 0.5 + WIDTH):
		if Geometry2D.get_closest_point_to_segment(e.global_position, from, to).distance_to(e.global_position) <= WIDTH:
			out.append(e)
	return out
