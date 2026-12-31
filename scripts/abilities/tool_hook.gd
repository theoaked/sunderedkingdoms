extends RefCounted
## Gancho do Barqueiro em luta: puxa uma criatura comum para o lado do
## jogador e a atordoa. Elite, campeão e chefe são pesados demais: quem voa até
## eles é o jogador. Sem alvo ao alcance, devolve o vigor.

const U := preload("res://scripts/abilities/arcane_util.gd")
const AU := preload("res://scripts/abilities/ability_util.gd")
const Rope := preload("res://scripts/vfx/hook_rope.gd")
const RANGE := 250.0
const STUN := 0.8
const SKILLS := ["blades", "heavy", "archery", "unarmed", "elemental", "shadow", "holy", "nature"]

static func cast(caster: Node, spell: Dictionary, stats: Node, _dir: Vector2, target: Vector2) -> void:
	var me := caster as Node2D
	var prey := U.pick_target(me, target, RANGE)
	if prey == null or not Grid.has_line_of_sight(Grid.cell_of(me), Grid.cell_of(prey)):
		stats.stamina = minf(stats.max_stamina, stats.stamina + caster.get_node("SpellCaster").effective_cost(spell))
		U.toast(Lang.t("Nenhum alvo ao alcance."))
		return
	Rope.throw(me, prey)
	var heavy := String(prey.get("rank")) in ["boss", "elite"]
	var mover: Node2D = me if heavy else prey
	var still: Node2D = prey if heavy else me
	var spot := _beside(mover, still)
	if spot != Grid.cell_of(mover):
		var from := mover.global_position
		AU.move_to_cell(mover, spot)
		_slide(mover, from)
	# Serve a qualquer personagem: usa a melhor skill de ataque dele.
	var info := spell.duplicate()
	info["skill"] = stats.best_skill(SKILLS)
	U.hit(caster, prey, AU.damage(caster, info, stats), "")
	if not heavy and is_instance_valid(prey) and not prey.stats.is_dead:
		if prey.get("swing"):
			prey.swing.cancel()
		AU.stun(prey, STUN)

## Célula livre ao lado de `still`, a mais próxima de quem vai ser levado.
static func _beside(mover: Node2D, still: Node2D) -> Vector2i:
	var from := Grid.cell_of(mover)
	var to := Grid.cell_of(still)
	var best := from
	var best_d := Vector2(from - to).length_squared()
	if Grid.cell_distance(from, to) <= 1:
		return from
	best_d = INF
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var c := to + d
		var gap := Vector2(c - from).length_squared()
		if gap < best_d and Grid.can_enter(c, mover):
			best = c
			best_d = gap
	return best

## O corpo já está na célula nova; o desenho vem deslizando.
static func _slide(who: Node2D, from: Vector2) -> void:
	var visual := who.get_node_or_null("Visual") as Node2D
	if visual == null:
		return
	var home := visual.position
	visual.position = home + from - who.global_position
	visual.create_tween().tween_property(visual, "position", home, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
