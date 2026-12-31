extends Node2D
## Efeito que permanece no chão (data/spells/area_skills.json, `zone: true`).
## Dura `duration` s e, a cada `every` s, atinge quem estiver no `radius`.
##
##  - fica no ponto mirado (`at_aim`), sob o dono, acompanha o dono (`follow`)
##    ou persegue o inimigo mais próximo a `seek` px/s;
##  - `targets`: no máximo esse número de inimigos por pulso, com um raio em cada;
##  - `slow`: fator de velocidade; `dot` {element, dps, duration};
##  - `heal`: cura o dono e os aliados dentro; `drain`: devolve parte do dano;
##  - `guard`: modificadores do dono enquanto ele estiver dentro;
##  - `restore` {stamina, mana}: recurso por pulso em que atingiu alguém;
##  - `ramp`: cada pulso soma essa fração ao dano;
##  - `opening`: multiplica o dano do primeiro pulso;
##  - `spread` [de, até]: o raio cresce entre essas partes de `radius`;
##  - `finale` {kind, mult}: ao acabar o tempo, "blast" acerta de novo quem está
##    dentro e "shards" lança `count` projéteis em volta, a até `range` px;
##  - `flammable`: fogo a explode (`explode`, chamado por ground_patch.gd).
## O dano não passa pelos efeitos "ao acertar" dos itens: um pulso repetido em
## muitos inimigos multiplicaria o bônus fixo de uma arma lendária.
## Mobs calmos não são provocados por uma zona que passa por eles.

const States := preload("res://scripts/combat/states.gd")
const U := preload("res://scripts/abilities/ability_util.gd")
const Arcane := preload("res://scripts/abilities/arcane_util.gd")
const Burst := preload("res://scripts/abilities/area_burst.gd")
const Art := preload("res://scripts/abilities/area_art.gd")
const PROJECTILE := preload("res://scenes/combat/projectile.tscn")
const DayLight := preload("res://scripts/world/day_light.gd")
## Zonas simultâneas da mesma magia por dono; a mais antiga sai.
const MAX_SAME := 2
const FADE := 0.45
const HUNT := 220.0

var source: Node2D
var stats: Stats
var spell: Dictionary
var radius := 64.0
var _base := 64.0
var left := 0.0
var age := 0.0
var pulses := 0
var _next := 0.0
var _serial := 0
var _props: Array = []
var _light: Node2D
var _stain: Node2D

static func cast(caster: Node, definition: Dictionary, attributes: Stats, dir: Vector2, target: Vector2) -> void:
	var body := caster as Node2D
	var world := Arcane.world_parent(caster.get_tree())
	var same := world.get_children().filter(func(n): return n.get_script() == load("res://scripts/abilities/ground_zone.gd") \
		and not n.is_queued_for_deletion() and n.source == caster and n.spell.name == definition.name)
	while same.size() >= MAX_SAME:
		same.pop_front().queue_free()
	var zone := new()
	zone.source = body
	zone.stats = attributes
	zone.spell = definition
	zone._base = float(definition.radius)
	zone.radius = zone._base
	if definition.has("spread"):
		zone._widen()
	zone.left = float(definition.duration)
	zone._serial = VFX.map_serial()
	zone.z_index = -1
	world.add_child(zone)
	zone.global_position = body.global_position
	if definition.get("at_aim", false):
		zone.global_position += (target - body.global_position).limit_length(float(definition.get("range", 200.0)))
	zone._light = DayLight.add_light(zone, Vector2.ZERO, zone._base * 1.5, Color.BLACK)
	if not definition.get("follow", false) and not definition.has("seek"):
		VFX.BigMoment.zone(VFX, definition, zone.global_position, zone.radius, zone.left, zone)
	var track := String(definition.get("skill_track", "magic"))
	if track != "magic":
		U.play(caster, "play_shoot" if track == "ranged" else "play_attack", dir)

func _ready() -> void:
	add_to_group("ground_zone")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stain = Art.Stain.under(self, String(spell.theme))
	_props = Art.scatter(_base * (float(spell.spread[1]) if spell.has("spread") else 1.0), String(spell.theme))

func _process(delta: float) -> void:
	if not is_instance_valid(source) or not is_instance_valid(stats) or stats.is_dead or _serial != VFX.map_serial():
		queue_free()
		return
	age += delta
	left -= delta
	if spell.has("spread"):
		_widen()
	if spell.get("follow", false):
		global_position = source.global_position
	elif spell.has("seek"):
		_hunt(delta)
	# Um tique que cai junto com o fim ainda conta.
	while _next <= age and _next < float(spell.duration) - 0.001:
		_next += float(spell.every)
		pulse()
	if left <= 0.0:
		queue_free()
		if spell.has("finale"):
			_finale(spell.finale)
		return
	queue_redraw()

func _widen() -> void:
	radius = _base * lerpf(float(spell.spread[0]), float(spell.spread[1]), clampf(age / float(spell.duration), 0.0, 1.0))

func _finale(end: Dictionary) -> void:
	if end.kind == "blast":
		VFX.spawn(String(Art.IMPACT.get(String(spell.theme), "")), global_position, {"radius": radius * 1.3})
		GameAudio.at("burst", global_position, -2)
		for enemy in _enemies(radius):
			_strike(enemy, float(end.mult))
		return
	for i in int(end.count):
		var shard := PROJECTILE.instantiate() as Projectile
		shard.vfx = {"trail": "arcane_trail", "impact": "arcane_impact"}
		shard.fx_id = "magic_bolt"
		shard.impact_sound = "magic_bolt"
		var amount := U.damage(source, spell, stats, float(end.mult))
		shard.crit = stats.last_hit_crit
		shard.global_position = global_position
		shard.setup(Vector2.from_angle(TAU * (i + 0.5) / int(end.count)), amount, 330.0, float(end.range), source, Arcane.color_of(spell.color))
		shard.info = {"element": String(spell.get("element", "")), "heavy": false}
		get_parent().add_child(shard)

func _hunt(delta: float) -> void:
	var best: Node2D = null
	var best_d := HUNT
	for enemy in _enemies(HUNT):
		var d := enemy.global_position.distance_to(global_position)
		if d < best_d:
			best = enemy
			best_d = d
	if best:
		global_position = global_position.move_toward(best.global_position, float(spell.seek) * delta)

func _enemies(reach: float) -> Array[Node2D]:
	return U.enemies_in_radius(get_tree(), global_position, reach).filter(func(e): return not Enemy.node_is_calm(e))

func pulse() -> void:
	var grow := 1.0 + float(spell.get("ramp", 0.0)) * pulses
	if pulses == 0:
		grow *= float(spell.get("opening", 1.0))
	pulses += 1
	var inside := global_position.distance_to(source.global_position) <= radius
	if inside and spell.has("guard"):
		stats.add_timed_modifier(spell.guard, float(spell.every))
	if spell.has("heal"):
		var amount := Arcane.scaled_amount(source, stats, spell, float(spell.heal), .1)
		Burst.heal_allies(source, global_position, radius, roundi(amount * (1.0 + stats.get_mod("heal_power"))), false)
	var element := String(spell.get("element", ""))
	if element in ["fire", "ice", "lightning"]:
		States.strike_ground(source, element, U.damage(source, spell, stats, grow), global_position, radius)
	var found := _enemies(radius)
	if spell.has("targets"):
		found.shuffle()
		found = found.slice(0, int(spell.targets))
	var drained := 0
	for enemy in found:
		drained += _strike(enemy, grow)
	if drained > 0 and spell.has("drain"):
		stats.heal(maxi(1, roundi(drained * (float(spell.drain) + stats.get_mod("drain_power") * .3))), false)
	if inside and not found.is_empty() and spell.has("restore"):
		stats.gain_stamina(float(spell.restore.get("stamina", 0)))
		stats.gain_mana(float(spell.restore.get("mana", 0)))

## O fogo solta de uma vez o dano dos pulsos que faltavam, e quem está dentro
## sai queimando em vez de envenenado.
func explode() -> void:
	queue_free()
	var rest := maxi(1, ceili(left / float(spell.every)))
	var force := rest * (1.0 + stats.get_mod("react_power_pct"))
	VFX.spawn("chain_explosion", global_position, {"radius": radius})
	VFX.word(global_position, String(States.REACTIONS.blast), "blast")
	States.teach("blast")
	for enemy in _enemies(radius):
		var amount := States.before(source, enemy, U.damage(source, spell, stats, float(spell.get("mult", 1.0)) * force), "fire")
		VFX.mark_hit_crit(enemy, stats.last_hit_crit)
		VFX.mark_hit_element(enemy, "fire")
		var life := enemy.get_node("Stats") as Stats
		life.take_damage(amount, source, false, "fire")
		if not life.is_dead:
			States.clear(enemy, "poisoned")
			States.apply(enemy, "burning", States.EMBER_TIME, maxf(1.0, amount * States.EMBER_PCT))

func _strike(enemy: Node2D, grow: float) -> int:
	var life := enemy.get_node("Stats") as Stats
	var base := -1
	if spell.has("defense_scale"):
		base = roundi(float(spell.damage) + stats.get_total_defense() * float(spell.defense_scale))
	var amount := U.damage(source, spell, stats, float(spell.get("mult", 1.0)) * grow, base)
	var element := String(spell.get("element", ""))
	amount = States.before(source, enemy, amount, element)
	VFX.mark_hit_crit(enemy, stats.last_hit_crit)
	VFX.mark_hit_element(enemy, element)
	if spell.has("targets"):
		Arcane.bolt(enemy.global_position + Vector2(randf_range(-14, 14), -120), enemy.global_position, Arcane.color_of(spell.color))
	else:
		VFX.mark_hit_dot(enemy)
	var before := life.hp
	life.take_damage(amount, source, false, String(spell.get("impact_sound", "arcane")))
	var gear := ItemTriggers.of(source)
	if gear:
		gear.technique_landed()
	# A tempestade molha antes de o raio cair.
	States.after(source, enemy, before - life.hp, element, false)
	if spell.get("wets", false):
		States.apply(enemy, "wet", States.WET_TIME)
	if life.is_dead:
		return before
	if spell.has("slow"):
		_slow(enemy)
	if spell.has("dot"):
		var force := U.power(stats, spell) * (1.0 + (stats.get_mod("bleed_pct") if spell.dot.element == "blood" else 0.0))
		ItemEffects.apply_burn(enemy, String(spell.dot.element), float(spell.dot.dps) * force, float(spell.dot.duration))
	return before - life.hp

## O inimigo guarda o fator mais forte até o tempo acabar. Renovar por cima
## de um atordoamento o prolongaria enquanto a zona durasse.
func _slow(enemy: Node2D) -> void:
	var factor := float(spell.slow)
	if not enemy.has_method("apply_slow"):
		return
	if "_slow_factor" in enemy and "_slow_time" in enemy and float(enemy.get("_slow_time")) > 0.0 \
			and float(enemy.get("_slow_factor")) < factor - 0.01:
		return
	enemy.apply_slow(factor, float(spell.every) + 0.25)

func _draw() -> void:
	var fade := minf(clampf(age / 0.25, 0.0, 1.0), clampf(left / FADE, 0.0, 1.0))
	var beat := 1.0 - clampf((age - (_next - float(spell.every))) / float(spell.every), 0.0, 1.0)
	var intensity := .8 if spell.get("light", false) else .34
	_light.color = Art.tint(spell) * (intensity * fade * (.65 + beat * .35))
	var seen := _props if not spell.has("spread") else _props.filter(func(p: Array) -> bool: return p[0].length() <= radius - 4.0)
	_stain.paint(radius, Color(Art.tint(spell), (0.4 + 0.22 * beat) * fade))
	Art.zone(self, spell, radius, age, fade, beat, seen)
