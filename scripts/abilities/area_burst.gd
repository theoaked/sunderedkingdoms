extends RefCounted
## Dano em área instantâneo com formas diferentes (data/spells/area_skills.json).
##
## `shape`:
##  - "circle": ao redor do dono, ou no ponto mirado com `at_aim`;
##    `waves` repete a cada `interval` s (com `echo`, as repetições valem só
##    essa fração do dano e da cura; com `bleed_last`, só a última faz sangrar);
##  - "cone": leque de `angle` graus à frente, com `radius` de alcance;
##  - "line": faixa à frente com `radius` de comprimento e `width` de largura;
##  - "scatter": `count` impactos de `hit_radius` sorteados dentro de `radius`.
##    Metade deles procura um inimigo dentro da área.
## `delay` (s) espera a queda. `mult` multiplica cada acerto. `heal` cura os
## aliados na área, `dot` {element, dps, duration} deixa queimadura ou veneno
## e `element` dá a cor do acerto. Atordoar, lentidão, sangramento, execução,
## emboscada, defesa e bônus contra mortos-vivos seguem o golpe (strike.gd).

const U := preload("res://scripts/abilities/ability_util.gd")
const Arcane := preload("res://scripts/abilities/arcane_util.gd")
const Strike := preload("res://scripts/abilities/strike.gd")
const Art := preload("res://scripts/abilities/area_art.gd")
const States := preload("res://scripts/combat/states.gd")

static func cast(caster: Node, spell: Dictionary, stats: Stats, dir: Vector2, target: Vector2) -> void:
	var body := caster as Node2D
	var center := body.global_position
	if spell.get("at_aim", false):
		center += (target - center).limit_length(float(spell.get("range", 200.0)))
	if dir.length() < 0.01:
		dir = Vector2.DOWN
	var track := String(spell.get("skill_track", "magic"))
	if track != "magic":
		U.play(caster, "play_shoot" if track == "ranged" else "play_attack", dir)
	var serial := VFX.map_serial()
	var delay := float(spell.get("delay", 0.0))
	var step := float(spell.get("interval", 0.3))
	if String(spell.shape) == "scatter":
		for i in int(spell.get("count", 5)):
			_later(caster, delay + step * i, _shard.bind(caster, spell, stats, center, i, serial))
		return
	var again := PerkSystem.strengthen(spell, float(spell.get("echo", 1.0))) if spell.has("echo") else spell
	var waves := int(spell.get("waves", 1))
	for i in waves:
		var now: Dictionary = spell if i == 0 else again
		if spell.get("bleed_last", false) and i < waves - 1:
			now = now.duplicate()
			now.erase("bleed")
		_later(caster, delay + step * i, _wave.bind(caster, now, stats, center, dir, serial))

static func _later(caster: Node, wait: float, what: Callable) -> void:
	if wait <= 0.0:
		what.call()
	else:
		caster.get_tree().create_timer(wait, false).timeout.connect(what)

static func _alive(caster: Variant, stats: Variant, serial: int) -> bool:
	return is_instance_valid(caster) and caster.is_inside_tree() and is_instance_valid(stats) \
		and not stats.is_dead and serial == VFX.map_serial()

static func _wave(caster: Variant, spell: Dictionary, stats: Variant, center: Vector2, dir: Vector2, serial: int) -> void:
	if not _alive(caster, stats, serial):
		return
	Art.burst(caster, spell, center, dir)
	for enemy in victims(caster.get_tree(), spell, center, dir):
		_hit(caster, spell, stats, enemy)
	_touch(caster, spell, stats, center, float(spell.radius), covers.bind(spell, center, dir))
	_heal(caster, spell, stats, center, float(spell.radius))

## Um dos impactos espalhados; os de índice par caem sobre um inimigo da área.
static func _shard(caster: Variant, spell: Dictionary, stats: Variant, center: Vector2, index: int, serial: int) -> void:
	if not _alive(caster, stats, serial):
		return
	var reach := float(spell.radius)
	var at := center + Vector2.from_angle(randf() * TAU) * reach * sqrt(randf())
	var near := U.enemies_in_radius(caster.get_tree(), center, reach)
	if index % 2 == 0 and not near.is_empty():
		at = near[randi() % near.size()].global_position
	var small := spell.duplicate()
	small.radius = float(spell.hit_radius)
	Art.burst(caster, small, at, Vector2.DOWN, true)
	_later(caster, Art.FALL, _land.bind(caster, spell, stats, at, serial))

static func _land(caster: Variant, spell: Dictionary, stats: Variant, at: Vector2, serial: int) -> void:
	if not _alive(caster, stats, serial):
		return
	for enemy in U.enemies_in_radius(caster.get_tree(), at, float(spell.hit_radius)):
		_hit(caster, spell, stats, enemy)
	_touch(caster, spell, stats, at, float(spell.hit_radius))

## O chão também reage ao elemento da magia (arbustos, manchas, nuvens).
static func _touch(caster: Node, spell: Dictionary, stats: Stats, at: Vector2, radius: float, inside := Callable()) -> void:
	var element: String = States.spell_hit(spell).element
	if not element.is_empty():
		States.strike_ground(caster, element, U.damage(caster, spell, stats, float(spell.get("mult", 1.0))), at, radius, inside)

## Inimigos atingidos pela forma da magia.
static func victims(tree: SceneTree, spell: Dictionary, center: Vector2, dir: Vector2) -> Array[Node2D]:
	var reach := float(spell.radius)
	var out: Array[Node2D] = []
	for enemy in U.enemies_in_radius(tree, center, reach):
		if covers(enemy.global_position, spell, center, dir):
			out.append(enemy)
	return out

## O ponto está dentro do cone ou da faixa? (O raio já foi conferido.)
static func covers(at: Vector2, spell: Dictionary, center: Vector2, dir: Vector2) -> bool:
	var to := at - center
	match String(spell.shape):
		"cone":
			# Quem está colado no dono conta mesmo um pouco fora do ângulo.
			return to.length() <= 24.0 or absf(dir.angle_to(to)) <= deg_to_rad(float(spell.angle)) / 2.0
		"line":
			return to.dot(dir) >= -8.0 and absf(to.dot(dir.orthogonal())) <= float(spell.width) / 2.0
	return true

static func _hit(caster: Node, spell: Dictionary, stats: Stats, enemy: Node2D) -> void:
	var element := String(spell.get("element", ""))
	VFX.mark_hit_element(enemy, element)
	Strike._apply(caster, spell, stats, enemy, float(spell.get("mult", 1.0)))
	var dot: Dictionary = spell.get("dot", {})
	if not dot.is_empty() and is_instance_valid(enemy) and not (enemy.get_node("Stats") as Stats).is_dead:
		ItemEffects.apply_burn(enemy, String(dot.element), float(dot.dps) * U.power(stats, spell), float(dot.duration))

static func _heal(caster: Node2D, spell: Dictionary, stats: Stats, center: Vector2, radius: float) -> void:
	if not spell.has("heal"):
		return
	var amount := Arcane.scaled_amount(caster, stats, spell, float(spell.heal), .3)
	heal_allies(caster, center, radius, roundi(amount * (1.0 + stats.get_mod("heal_power"))))

## Cura o dono e os aliados vivos dentro do círculo.
static func heal_allies(caster: Node2D, center: Vector2, radius: float, amount: int, direct := true) -> void:
	for ally in [caster] + caster.get_tree().get_nodes_in_group("ally"):
		if ally is Node2D and center.distance_to(ally.global_position) <= radius:
			var life := ally.get_node_or_null("Stats") as Stats
			if life and not life.is_dead and life.hp < life.max_hp:
				life.heal(maxi(1, amount), direct)
