extends Node2D
## Um selo permanece no mapa no qual foi conjurado. Cada pulso consulta as
## criaturas ainda dentro do círculo, inclusive aliados recém-invocados.
## `opening` multiplica o dano do primeiro pulso. Com `element`, cada pulso
## deixa o estado dele; `wets` molha quem estiver dentro.

const Stain := preload("res://scripts/vfx/ground_stain.gd")
const U := preload("res://scripts/abilities/arcane_util.gd")
const States := preload("res://scripts/combat/states.gd")
const INTERVAL := 0.85

var source: Node2D
var stats: Stats
var spell: Dictionary
## Passivas de ritmo encurtam o intervalo (area_mods.gd).
var interval := INTERVAL
var remaining: int
var clock := 0.0
var radius: float
var tint: Color
var serial: int
var _light: Node2D
var _stain: Node2D

static func cast(caster: Node2D, definition: Dictionary, attributes: Stats, _dir: Vector2, target: Vector2) -> void:
	var seal := new()
	seal.source = caster
	seal.stats = attributes
	seal.spell = definition
	seal.serial = VFX.map_serial()
	seal.radius = float(definition.radius)
	seal.remaining = int(definition.pulses)
	seal.interval = float(definition.get("interval", INTERVAL))
	seal.tint = U.color_of(definition.color)
	seal.z_index = -1
	seal._stain = Stain.under(seal, "runes")
	U.world_parent(caster.get_tree()).add_child(seal)
	seal.global_position = caster.global_position
	if not definition.get("centered", false):
		seal.global_position += (target - caster.global_position).limit_length(float(definition.range))
	seal._light = DayLight.add_light(seal, Vector2.ZERO, seal.radius * 1.5, seal.tint * .45)
	# Brasa no chão clareia também de dia.
	if VFX.spell_vfx(definition, "cast") == "fire_cast":
		VFX.moment_light().add(seal.global_position, seal.radius * 1.5, seal.tint, .4, 0.0, seal._glow)
	seal._pulse()

func _glow() -> float:
	return clampf(1.0 - clock / interval, 0.0, 1.0) if remaining <= 0 else 1.0

func _process(delta: float) -> void:
	if not is_instance_valid(source) or not is_instance_valid(stats) or stats.is_dead or serial != VFX.map_serial():
		queue_free()
		return
	clock += delta
	if clock >= interval:
		if remaining <= 0:
			queue_free()
			return
		clock -= interval
		_pulse()
	queue_redraw()

func _pulse() -> void:
	remaining -= 1
	if spell.has("heal"):
		var amount := U.scaled_amount(source, stats, spell, float(spell.heal), .16)
		amount = maxi(1, roundi(amount * (1.0 + stats.get_mod("heal_power"))))
		for ally in [source] + get_tree().get_nodes_in_group("ally"):
			if ally is Node2D and global_position.distance_to(ally.global_position) <= radius:
				var life := ally.get_node_or_null("Stats") as Stats
				if life and not life.is_dead:
					life.heal(amount, false)
	if float(spell.damage) <= 0.0:
		return
	var first := remaining == int(spell.pulses) - 1
	var base := float(spell.damage) + U.magic_power(source) * float(spell.gear_scale)
	base += stats.get_total_defense() * float(spell.get("defense_scale", 0.0))
	var drained := 0
	var element := String(spell.get("element", ""))
	if element in ["fire", "ice", "lightning"]:
		States.strike_ground(source, element, roundi(base), global_position, radius)
	for enemy in U.enemies_near(get_tree(), global_position, radius):
		var dmg := roundi(stats.compute_damage(roundi(base), "magic", true, spell.skill) * (float(spell.get("opening", 1.0)) if first else 1.0))
		VFX.mark_hit_crit(enemy, stats.last_hit_crit)
		var dealt := U.hit(source, enemy, dmg, element, false)
		drained += dealt
		States.after(source, enemy, dealt, element, false)
		if spell.get("wets", false) and is_instance_valid(enemy):
			States.apply(enemy, "wet", States.WET_TIME)
		if spell.has("slow") and is_instance_valid(enemy) and enemy.has_method("apply_slow"):
			enemy.apply_slow(float(spell.slow), interval + .3)
	if drained > 0 and spell.has("drain"):
		stats.heal(maxi(1, roundi(drained * float(spell.drain) * (1.0 + stats.get_mod("drain_power")))), false)

func _draw() -> void:
	var t := clock / interval
	var fade := 1.0 - t if remaining == 0 else 1.0
	_light.color = tint * ((.2 + .25 * (1.0 - t)) * fade)
	for i in 12:
		var a := TAU*i/12 + t*TAU/12
		var p := Vector2.from_angle(a) * radius * (.38 + .46 * t)
		draw_line(p,p+Vector2.UP*(2+5*t),Color(tint.lightened(.5),fade*sin(t*PI)),1.4)
	var edge := Color(tint, (.52 + .4 * (1.0 - t)) * fade)
	_stain.paint(radius, Color(tint, (.36 + .26 * (1.0 - t)) * fade))
	for i in 8:
		var a := i * TAU / 8
		var d := Vector2.from_angle(a)
		var p := d * radius
		var side := d.orthogonal() * 3
		draw_colored_polygon(PackedVector2Array([p + d * 4, p + side, p - d * 8, p - side]), edge)
		draw_line(d * (radius - 10), d.rotated(TAU * 3 / 8) * (radius - 10), Color(edge, .24 * fade))
