extends Node
## Estados de uma criatura ou do jogador, todos no mesmo lugar: queimando,
## gelado, molhado, envenenado, sangrando e marcado. É um nó filho ("States"),
## criado na primeira vez e que some quando não resta nada.
##
## Entram por `apply` (duração e, se houver, dano por segundo) ou sozinhos, pelo
## elemento do golpe (`after`). Quem mostra: Nameplate e HUDStatus.
##
## REAÇÕES (`after`, um golpe em quem já tem um estado):
##   conduct  molhado + raio          o raio salta para os vizinhos e atordoa
##   shatter  gelado + golpe pesado   o gelo quebra: dano extra ao redor
##   combust  queimando + envenenado  explode
##   feast    sangrando + sombra      cura quem bateu
##   thaw     fogo em gelado, gelo em queimando, água em fogo: apaga e molha
##   wildfire fogo perto de arbusto   o arbusto queima e fere quem estiver perto
## No chão, sem precisar de alvo (ground_patch.gd e ground_zone.gd):
##   charge   raio em poça ou água    a água dá choque em quem está nela
##   blast    fogo na Nuvem Tóxica    a nuvem explode com o dano que faltava
## Valem nos dois sentidos: `mob_hit` faz o mesmo com o jogador.
##
## FAMÍLIAS (`FAMILIES`, campo `family` do mob): WEAK a mais contra uma fraqueza,
## WEAK a menos contra uma resistência. Nunca imunidade.
##
## Sem class_name: use `const States := preload("res://scripts/combat/states.gd")`.

signal changed

const TICK := 1.0
const COLD_TIME := 4.0
const WET_TIME := 6.0
const MARK_TIME := 6.0
## Flecha que acerta daqui para longe marca (talento Olho de Águia): 5 passos,
## com meio passo de folga porque o alvo se mexe.
const FAR_SHOT := 4.5 * 32.0
## Dano a mais que um marcado recebe.
const MARK_BONUS := 0.1
## Um golpe de fogo sem queimadura própria deixa esta parte do dano por segundo.
const EMBER_PCT := 0.03
const EMBER_TIME := 3.0
const CONDUCT := {"pct": 0.6, "targets": 3, "radius": 128.0, "stun": 0.5}
const SHATTER := {"pct": 0.7, "radius": 72.0}
const COMBUST := {"pct": 1.6, "radius": 80.0}
## `gap`: folga entre duas curas de quem bate. Sem ela, uma área sobre um bando
## que sangra enchia a vida de uma vez.
const FEAST := {"pct": 0.25, "of_life": 0.06, "gap": 0.6}
const WILDFIRE := {"time": 4.0, "aimed_time": 6.0, "trail_time": 3.0, "radius": 40.0, "pct": 0.1}
## Folga entre duas reações iguais no mesmo alvo.
const REACT_GAP := 1.5
## O jogador sofre reações mais fracas: parte da vida máxima.
const ON_PLAYER := {"combust": 0.1, "shatter": 0.35, "conduct": 0.3}
const WEAK := 0.25

const KINDS := {
	"burning": {"element": "fire", "status": "burn_fire", "color": Color(1.0, 0.5, 0.12)},
	"cold": {"element": "ice", "status": "frost_slow", "color": Color(0.55, 0.9, 1.0)},
	"wet": {"element": "water", "status": "", "color": Color(0.3, 0.6, 1.0)},
	"poisoned": {"element": "poison", "status": "burn_poison", "color": Color(0.5, 0.95, 0.3)},
	"bleeding": {"element": "blood", "status": "bleed", "color": Color(0.95, 0.15, 0.2)},
	"marked": {"element": "shadow", "status": "burn_shadow", "color": Color(0.8, 0.5, 1.0)},
}
## Mais fáceis de aproveitar primeiro: a placa mostra só três.
const ORDER := ["wet", "cold", "burning", "poisoned", "bleeding", "marked"]
static var NAMES := Lang.dict({"burning": "Queimando", "cold": "Gelado", "wet": "Molhado", "poisoned": "Envenenado",
	"bleeding": "Sangrando", "marked": "Marcado"})
static var REACTIONS := Lang.dict({"conduct": "Descarga", "shatter": "Estilhaço", "combust": "Combustão", "feast": "Banquete",
	"thaw": "Vapor", "wildfire": "Fogo no mato", "charge": "Água eletrificada", "blast": "Nuvem em chamas"})
static var LESSONS := Lang.dict({
	"conduct": "Descarga: o raio salta de quem está molhado para os vizinhos.",
	"shatter": "Estilhaço: um golpe pesado quebra o gelo de quem está gelado.",
	"combust": "Combustão: fogo e veneno juntos explodem.",
	"feast": "Banquete: sombra em quem sangra cura quem bateu.",
	"thaw": "Vapor: fogo e gelo se apagam e deixam o alvo molhado.",
	"wildfire": "Fogo no mato: arbustos queimam e ferem quem estiver perto. Mire num arbusto com uma magia de fogo para acendê-lo.",
	"charge": "Água eletrificada: raio numa poça ou em água rasa dá choque em todos os inimigos que estiverem nela.",
	"blast": "Nuvem em chamas: fogo na Nuvem Tóxica explode de uma vez todo o dano que ela ainda causaria."})
const FX := {"conduct": "hit_lightning", "shatter": "ice_shatter", "combust": "chain_explosion", "feast": "lifesteal", "thaw": "puff_small"}

const FAMILIES := {
	"beast": {"weak": "fire", "strong": "ice"},
	"undead": {"weak": "holy", "strong": "shadow"},
	"frost": {"weak": "fire", "strong": "ice"},
	"flame": {"weak": "ice", "strong": "fire"},
	"plant": {"weak": "fire", "strong": "lightning"},
	"vermin": {"weak": "ice", "strong": "poison"},
	"folk": {"weak": "poison", "strong": "holy"},
	"stone": {"weak": "lightning", "strong": "poison"},
}
static var FAMILY_NAMES := Lang.dict({"beast": "Fera", "undead": "Morto-vivo", "frost": "Gelo", "flame": "Fogo", "plant": "Planta",
	"vermin": "Praga", "folk": "Gente", "stone": "Pedra"})

var left := {}
var dps := {}
## Último dano contínuo posto (tooltips e testes).
var element := ""
var _acc := 0.0
var _gaps := {}

# --- Consulta ----------------------------------------------------------------

static func of(who: Node) -> Node:
	if not is_instance_valid(who):
		return null
	var n := who.get_node_or_null("States")
	return n if n != null and not n.is_queued_for_deletion() else null

static func has(who: Node, kind: String) -> bool:
	var s := of(who)
	return s != null and float(s.left.get(kind, 0.0)) > 0.0

static func time_left(who: Node, kind: String) -> float:
	var s := of(who)
	return float(s.left.get(kind, 0.0)) if s else 0.0

## Estados ativos, na ordem em que a placa mostra.
static func list(who: Node) -> Array[String]:
	var out: Array[String] = []
	for kind: String in ORDER:
		if has(who, kind):
			out.append(kind)
	return out

static func kind_of(p_element: String) -> String:
	for kind: String in KINDS:
		if KINDS[kind].element == p_element:
			return kind
	return ""

static func family(who: Node) -> Dictionary:
	var id: Variant = who.get("enemy_id") if is_instance_valid(who) else null
	return FAMILIES.get(MobDB.get_mob(String(id)).get("family", ""), {}) if id != null and who.is_in_group("enemy") else {}

## 1,25 contra a fraqueza da família, 0,75 contra a resistência.
static func factor(who: Node, p_element: String) -> float:
	if p_element.is_empty():
		return 1.0
	var f := family(who)
	return 1.0 + WEAK if f.get("weak") == p_element else (1.0 - WEAK if f.get("strong") == p_element else 1.0)

## Elemento e peso de uma magia, para `before` e `after`.
static func spell_hit(spell: Dictionary, id := "") -> Dictionary:
	var el := String(spell.get("element", ""))
	for block in ["chain", "strike", "drain", "curse", "dot"]:
		if el.is_empty() and spell.get(block) is Dictionary:
			el = String(spell[block].get("element", ""))
	if el.is_empty() and not id.is_empty():
		el = PerkSystem.element_of(id)
	return {"element": el, "heavy": is_heavy(spell)}

static func is_heavy(spell: Dictionary) -> bool:
	return bool(spell.get("heavy", str(spell.get("skill", "")) in ["heavy", "defense"] or spell.has("stun")))

# --- Entrada -----------------------------------------------------------------

static func apply(who: Node, kind: String, seconds: float, per_second := 0.0) -> void:
	if not is_instance_valid(who) or seconds <= 0.0 or not KINDS.has(kind):
		return
	var life := who.get_node_or_null("Stats") as Stats
	if life == null or life.is_dead:
		return
	if kind == "burning" and (has(who, "wet") or in_water(who)):
		clear(who, "wet")
		return
	if kind == "wet" and has(who, "burning"):
		clear(who, "burning")
	var s := of(who)
	if s == null:
		s = (load("res://scripts/combat/states.gd") as GDScript).new()
		s.name = "States"
		var old := who.get_node_or_null("States")
		if old:
			who.remove_child(old)
			old.queue_free()
		who.add_child(s)
	var fresh := not has(who, kind)
	s.left[kind] = maxf(float(s.left.get(kind, 0.0)), seconds)
	if per_second > 0.0:
		s.dps[kind] = maxf(float(s.dps.get(kind, 0.0)) if not fresh else 0.0, per_second)
		s.element = KINDS[kind].element
	var fx := String(KINDS[kind].status)
	if not fx.is_empty() and who is Node2D:
		VFX.spawn(fx, (who as Node2D).global_position, {"target": who, "duration": seconds})
	s.changed.emit()

static func clear(who: Node, kind := "") -> void:
	var s := of(who)
	if s == null:
		return
	if kind.is_empty():
		s.left.clear()
		s.dps.clear()
	else:
		s.left.erase(kind)
		s.dps.erase(kind)
	s.changed.emit()
	if s.left.is_empty() and s._gaps.is_empty():
		s.queue_free()

# --- Golpes ------------------------------------------------------------------

## Dano depois da família, da marca e dos talentos contra quem tem um estado.
static func before(attacker: Node, who: Node, damage: int, p_element: String) -> int:
	var f := factor(who, p_element)
	if has(who, "marked"):
		f *= 1.0 + MARK_BONUS
	var own := attacker.get_node_or_null("Stats") as Stats if is_instance_valid(attacker) else null
	if own:
		for kind in list(who):
			f *= 1.0 + own.get_mod("vs_%s_pct" % kind)
		if who.has_method("is_slowed") and who.is_slowed():
			f *= 1.0 + own.get_mod("vs_slowed_pct")
	return maxi(1, roundi(damage * f))

## O golpe entrou: primeiro reage com o que havia, depois deixa o estado dele.
static func after(attacker: Node, who: Node, dealt: int, p_element: String, heavy: bool) -> void:
	if dealt <= 0 or not is_instance_valid(who) or not (who is Node2D):
		return
	# Primeiro o chão: o Vapor desta mesma pancada já encontra a poça.
	_ground().touch(attacker if is_instance_valid(attacker) else null, p_element, dealt, who.global_position)
	if p_element == "lightning" and (has(who, "wet") or in_water(who)):
		_conduct(attacker, who, dealt)
	if heavy and has(who, "cold"):
		_shatter(attacker, who, dealt)
	if p_element == "shadow" and has(who, "bleeding"):
		_feast(attacker, who, dealt)
	if p_element == "fire":
		_wildfire(attacker, who, dealt)
	if p_element == "fire" and has(who, "cold") or p_element == "ice" and has(who, "burning"):
		_thaw(attacker, who)
	else:
		match p_element:
			"fire":
				if not has(who, "burning"):
					apply(who, "burning", EMBER_TIME * _longer(attacker), maxf(1.0, dealt * EMBER_PCT))
			"ice": apply(who, "cold", COLD_TIME * _longer(attacker))
			"water": apply(who, "wet", WET_TIME * _longer(attacker))
	if has(who, "burning") and has(who, "poisoned"):
		_combust(attacker, who, dealt)

## Manchas do chão. Carregado na hora: ele também usa este script.
static func _ground() -> GDScript:
	return load("res://scripts/combat/ground_patch.gd")

static func _longer(attacker: Node) -> float:
	var own := attacker.get_node_or_null("Stats") as Stats if is_instance_valid(attacker) else null
	return 1.0 + (own.get_mod("state_duration_pct") if own else 0.0)

## Golpe de criatura no jogador. `p_element` = campo `element` do mob.
static func mob_hit(mob: Node, who: Node, damage: int, heavy: bool, p_element: String, bites: bool) -> void:
	var life := who.get_node_or_null("Stats") as Stats
	if life == null or life.is_dead or life.invulnerable:
		return
	if heavy and has(who, "cold") and _ready_for(who, "shatter"):
		clear(who, "cold")
		_show("shatter", who)
		life.take_damage(roundi(damage * ON_PLAYER.shatter), null, false, "ice")
	if p_element == "lightning" and (has(who, "wet") or in_water(who)) and _ready_for(who, "conduct"):
		clear(who, "wet")
		_show("conduct", who)
		life.take_damage(roundi(damage * ON_PLAYER.conduct), null, false, "lightning")
	if p_element == "shadow" and has(who, "bleeding") and _ready_for(who, "feast"):
		_show("feast", who)
		(mob.get_node("Stats") as Stats).mend(roundi(damage * 2.0))
	if life.is_dead:
		return
	if p_element == "fire" and has(who, "cold") or p_element == "ice" and has(who, "burning"):
		_thaw(mob, who)
	else:
		match p_element:
			"fire": apply(who, "burning", 3.0, maxf(1.0, damage * 0.08))
			"ice": apply(who, "cold", 3.0)
			"water": apply(who, "wet", 5.0)
	if bites:
		apply(who, "bleeding", 4.0, maxf(1.0, damage * 0.06))
	if has(who, "burning") and has(who, "poisoned") and _ready_for(who, "combust"):
		clear(who, "burning")
		clear(who, "poisoned")
		_show("combust", who)
		life.take_damage(life.past_defense(roundi(life.max_hp * ON_PLAYER.combust)), null, false, "fire")

## Flecha solta em `from` acertou `who`: de longe, o Olho de Águia marca. O
## próprio disparo que marca não ganha o bônus.
static func far_shot(attacker: Node, who: Node2D, from: Vector2) -> void:
	var own := attacker.get_node_or_null("Stats") as Stats if is_instance_valid(attacker) else null
	var seconds := own.get_mod("far_mark_time") if own else 0.0
	if seconds > 0.0 and from.distance_to(who.global_position) >= FAR_SHOT:
		apply(who, "marked", seconds * _longer(attacker))

# --- Reações -----------------------------------------------------------------

static func _ready_for(who: Node, reaction: String) -> bool:
	var s := of(who)
	if s == null:
		apply(who, "marked", 0.01)
		s = of(who)
		if s == null:
			return false
	if float(s._gaps.get(reaction, 0.0)) > 0.0:
		return false
	s._gaps[reaction] = REACT_GAP
	return true

## Força das reações de quem bateu e o que os talentos dão por reagir.
static func _react(attacker: Node, who: Node, reaction: String) -> float:
	_show(reaction, who)
	var own := attacker.get_node_or_null("Stats") as Stats if is_instance_valid(attacker) else null
	if own == null:
		return 1.0
	if attacker.is_in_group("player"):
		teach(reaction)
		EventBus.state_reaction.emit(reaction, who)
		if own.get_mod("react_heal_pct") > 0.0:
			own.heal(roundi(own.max_hp * own.get_mod("react_heal_pct")), false)
		if own.get_mod("react_barrier_pct") > 0.0:
			own.set_barrier("reaction", roundi(own.max_hp * own.get_mod("react_barrier_pct")), 5.0)
		own.gain_mana(own.max_mana * own.get_mod("react_mana_pct"))
		own.gain_stamina(own.max_stamina * own.get_mod("react_stamina_pct"))
		if own.get_mod("react_speed_pct") > 0.0:
			own.add_timed_modifier({"move_speed_pct": own.get_mod("react_speed_pct")}, 3.0)
	return 1.0 + own.get_mod("react_power_pct")

## A primeira vez de cada reação explica o que houve.
static func teach(reaction: String) -> void:
	if not GameState.get_flag("reacao_" + reaction, false):
		GameState.set_flag("reacao_" + reaction, true)
		EventBus.toast_requested.emit(String(LESSONS[reaction]))

static func _show(reaction: String, who: Node) -> void:
	var at := (who as Node2D).global_position
	if FX.has(reaction):
		VFX.spawn(FX[reaction], at, {"target": who, "radius": 64.0})
	VFX.word(at, String(REACTIONS[reaction]), reaction)

static func _near(who: Node2D, radius: float) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in who.get_tree().get_nodes_in_group("enemy"):
		if e == who or not (e is Node2D) or not e.has_node("Stats") or Enemy.node_is_calm(e):
			continue
		if not (e.get_node("Stats") as Stats).is_dead and (e as Node2D).global_position.distance_to(who.global_position) <= radius:
			out.append(e)
	out.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_squared_to(who.global_position) < b.global_position.distance_squared_to(who.global_position))
	return out

## Dano de reação: na cor do elemento, sem novos efeitos nem novas reações.
static func _burst(attacker: Node, who: Node2D, amount: float, p_element: String) -> void:
	VFX.mark_hit_element(who, p_element)
	VFX.mark_hit_crit(who, false)
	(who.get_node("Stats") as Stats).take_damage(maxi(1, roundi(amount * factor(who, p_element))),
		attacker if is_instance_valid(attacker) else null, false, p_element)

static func _conduct(attacker: Node, who: Node2D, dealt: int) -> void:
	if not _ready_for(who, "conduct"):
		return
	clear(who, "wet")
	var force := _react(attacker, who, "conduct")
	var prev := who.global_position
	if who.has_method("apply_slow"):
		who.apply_slow(0.05, CONDUCT.stun)
	for n in _near(who, CONDUCT.radius).slice(0, CONDUCT.targets):
		VFX.spawn("chain_bolt", prev, {"to": n.global_position, "color": Color(0.72, 0.8, 1.0)})
		prev = n.global_position
		if n.has_method("apply_slow"):
			n.apply_slow(0.05, CONDUCT.stun)
		_burst(attacker, n, dealt * CONDUCT.pct * force, "lightning")

static func _shatter(attacker: Node, who: Node2D, dealt: int) -> void:
	if not _ready_for(who, "shatter"):
		return
	clear(who, "cold")
	var force := _react(attacker, who, "shatter")
	for n in _near(who, SHATTER.radius) + ([who] as Array[Node2D]):
		_burst(attacker, n, dealt * SHATTER.pct * force, "ice")

static func _combust(attacker: Node, who: Node2D, dealt: int) -> void:
	if not _ready_for(who, "combust"):
		return
	var s := of(who)
	var rest := 0.0
	for kind in ["burning", "poisoned"]:
		rest += float(s.dps.get(kind, 0.0)) * minf(6.0, float(s.left.get(kind, 0.0)))
	clear(who, "burning")
	clear(who, "poisoned")
	var force := _react(attacker, who, "combust")
	for n in _near(who, COMBUST.radius) + ([who] as Array[Node2D]):
		_burst(attacker, n, maxf(rest, dealt * 0.25) * COMBUST.pct * force, "fire")

static func _feast(attacker: Node, who: Node2D, dealt: int) -> void:
	var own := attacker.get_node_or_null("Stats") as Stats if is_instance_valid(attacker) else null
	if own == null:
		return
	var now := Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)
	if now - float(attacker.get_meta(&"feast_at", -INF)) < FEAST.gap or not _ready_for(who, "feast"):
		return
	attacker.set_meta(&"feast_at", now)
	var force := _react(attacker, who, "feast")
	own.heal(roundi((dealt * FEAST.pct + own.max_hp * FEAST.of_life) * force), false)

static func _thaw(attacker: Node, who: Node2D) -> void:
	clear(who, "cold")
	clear(who, "burning")
	if _ready_for(who, "thaw"):
		if is_instance_valid(attacker) and attacker.is_in_group("player"):
			_react(attacker, who, "thaw")
		else:
			_show("thaw", who)
	apply(who, "wet", WET_TIME)
	if who.is_in_group("enemy") and is_instance_valid(attacker) and attacker.is_in_group("player"):
		_ground().lay("puddle", attacker, who.global_position, 34.0, _ground().PUDDLE_TIME)

# --- Chão --------------------------------------------------------------------

## Pés em água rasa: apaga o fogo e conduz o raio.
static func in_water(who: Node) -> bool:
	return who is Node2D and who.is_inside_tree() and Footing.surface_at((who as Node2D).global_position) == "water"

const Footing := preload("res://scripts/audio/player_footsteps.gd")

static func _wildfire(attacker: Node, who: Node2D, dealt: int) -> void:
	var map := WorldManager.get_current_map() as GameMap
	if map == null or not map.has_method("burn_bush"):
		return
	var center := Grid.cell_of(who)
	for y in range(-1, 2):
		for x in range(-1, 2):
			var cell := center + Vector2i(x, y)
			if not map.burn_bush(cell):
				continue
			_flames(map, attacker, Grid.cell_to_world(cell), _react(attacker, who, "wildfire") * maxf(1.0, dealt * WILDFIRE.pct), WILDFIRE.time)
			return

## Magia de fogo mirada num arbusto, sem alvo por perto: acende e espera quem
## chegar. Sem alvo não há reação: não rende vida, mana nem barreira.
static func light_bush(attacker: Node, cell: Vector2i, damage: int) -> bool:
	var map := WorldManager.get_current_map() as GameMap
	if map == null or not map.burn_bush(cell):
		return false
	var own := attacker.get_node_or_null("Stats") as Stats if is_instance_valid(attacker) else null
	var at := Grid.cell_to_world(cell)
	teach("wildfire")
	VFX.word(at, String(REACTIONS.wildfire), "wildfire")
	_flames(map, attacker, at, (1.0 + (own.get_mod("react_power_pct") if own else 0.0)) * maxf(1.0, damage * WILDFIRE.pct), WILDFIRE.aimed_time)
	return true

## Área de fogo: acende até `BUSHES` arbustos dentro dela, longe de quem lançou.
static func burn_area(attacker: Node, damage: int, at: Vector2, radius: float, covers := Callable()) -> void:
	if not is_instance_valid(attacker) or not attacker.is_in_group("player"):
		return
	var center := Grid.world_to_cell(at)
	var n := ceili(radius / Grid.TILE)
	var lit := 0
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			var spot := Grid.cell_to_world(center + Vector2i(x, y))
			if spot.distance_to(at) > radius or spot.distance_to((attacker as Node2D).global_position) < WILDFIRE.radius + 16.0 \
					or covers.is_valid() and not covers.call(spot):
				continue
			if light_bush(attacker, center + Vector2i(x, y), damage):
				lit += 1
				if lit >= BUSHES:
					return

const BUSHES := 3

## Um elemento caiu sobre uma área: arbustos, manchas e nuvens dentro dela.
static func strike_ground(attacker: Node, p_element: String, damage: int, at: Vector2, radius: float, covers := Callable()) -> void:
	_ground().touch(attacker, p_element, damage, at, radius, covers)
	if p_element == "fire":
		burn_area(attacker, damage, at, radius, covers)

## Chamas que a Seta de Fogo deixa onde termina (talento Rastro de Brasas):
## `per_second` já com a força; não queimam quem as fez nem pegam na água.
static func leave_flames(attacker: Node, at: Vector2, per_second: float) -> void:
	var map := WorldManager.get_current_map() as GameMap
	if map == null or Footing.surface_at(at) == "water" or _ground().puddle_at(at):
		return
	var own := attacker.get_node_or_null("Stats") as Stats if is_instance_valid(attacker) else null
	var power := 1.0 + (own.get_mod("zone_power_pct") if own else 0.0)
	var longer := 1.0 + (own.get_mod("zone_duration_pct") if own else 0.0)
	_flames(map, attacker, at, maxf(1.0, per_second * power), WILDFIRE.trail_time * longer, true)

static func _flames(map: Node2D, attacker: Node, at: Vector2, force: float, seconds: float, trail := false) -> void:
	var fire := Wildfire.new()
	fire.attacker = attacker
	fire.force = force
	fire.left = seconds
	fire.trail = trail
	fire.position = map.to_local(at)
	map.add_child(fire)

## Chamas no chão. As de um arbusto queimam quem ficar perto, jogador
## inclusive; as do talento (`trail`) só ferem inimigos.
class Wildfire extends Node2D:
	var attacker: Node
	var force := 1.0
	var left: float = WILDFIRE.time
	var trail := false
	var _next := 0.0
	var _age := 0.0
	var _tongues: Array = []

	func _ready() -> void:
		add_to_group("ground_flames")
		# Poucas e baixas: a marca queimada embaixo é o que se quer ver.
		var many := 3 if trail else 4
		for i in many:
			_tongues.append([Vector2.from_angle(TAU * i / many + 0.6) * Vector2(1.0, 0.75) * (13.0 if trail else 20.0), i * 1.7, 12.0 if i % 2 else 9.0])
		if trail:
			BigMoment.play(VFX, "ember_trail", {"mark": "burn", "life": 6, "light": [1.0, 0.55, 0.2], "strength": 0.3, "reach": 1.2, "time": 0.4}, global_position, {"radius": 22.0, "fire": self})
			return
		VFX.spawn("fire_explosion_small", global_position)
		BigMoment.play(VFX, "wildfire", {"mark": "burn", "life": 12, "light": [1.0, 0.55, 0.2], "strength": 0.5, "reach": 1.6, "time": 0.5}, global_position, {"radius": 30.0, "fire": self})

	func _draw() -> void:
		var fade := clampf(minf(left / 0.5, _age / 0.2), 0.0, 1.0)
		for t: Array in _tongues:
			_tongue(t[0].round(), t[2], t[1], fade)
			# Uma fagulha que sobe de cada chama.
			var rise := fposmod(_age * 1.2 + t[1], 1.0)
			draw_rect(Rect2((t[0] + Vector2(sin(_age * 3.0 + t[1]) * 3.0, -8.0 - rise * 14.0)).round(), Vector2.ONE), Color(1.0, 0.75, 0.35, fade * (1.0 - rise)))

	## Uma chama baixa em pixels inteiros: borda vermelha, meio laranja, miolo claro.
	func _tongue(at: Vector2, tall: float, phase: float, fade: float) -> void:
		var beat := floorf(_age * 10.0) + phase * 5.0
		var h := int(tall + sin(beat * 2.3) * 2.0)
		for layer: Array in [[1.0, 3.6, Color("e8401c")], [0.72, 2.5, Color("ff8a24")], [0.4, 1.4, Color("ffe07a")]]:
			var top := int(h * float(layer[0]))
			for y in top:
				var k := y / float(top)
				var wide := roundf(float(layer[1]) * sin(PI * (0.3 + 0.7 * k)))
				var sway := roundf(sin(beat * 1.7 + y * 0.45) * 1.6 * y / h)
				draw_rect(Rect2(at + Vector2(sway - wide, -y), Vector2(wide * 2.0 + 1.0, 1.0)), Color(layer[2], fade))

	func _process(delta: float) -> void:
		left -= delta
		_next -= delta
		_age += delta
		queue_redraw()
		if left <= 0.0:
			queue_free()
			return
		if _next > 0.0:
			return
		_next = 0.5
		(load("res://scripts/combat/ground_patch.gd") as GDScript).touch(attacker if is_instance_valid(attacker) else null, "fire", roundi(force), global_position, WILDFIRE.radius * 0.5)
		var near := get_tree().get_nodes_in_group("enemy")
		if not trail:
			near += get_tree().get_nodes_in_group("player")
		for n in near:
			if n is Node2D and n.has_node("Stats") and n.global_position.distance_to(global_position) <= WILDFIRE.radius \
					and not Enemy.node_is_calm(n):
				(load("res://scripts/combat/states.gd") as GDScript).apply(n, "burning", 2.5, force)

const BigMoment := preload("res://scripts/vfx/big_moment.gd")

# --- Tempo -------------------------------------------------------------------

func _process(delta: float) -> void:
	for r: String in _gaps.keys():
		_gaps[r] = float(_gaps[r]) - delta
		if _gaps[r] <= 0.0:
			_gaps.erase(r)
	var life := get_parent().get_node_or_null("Stats") as Stats
	if life == null or life.is_dead:
		queue_free()
		return
	if left.has("burning") and in_water(get_parent()):
		clear(get_parent(), "burning")
	var ended := false
	for kind: String in left.keys():
		left[kind] = float(left[kind]) - delta
		if left[kind] <= 0.0:
			left.erase(kind)
			dps.erase(kind)
			ended = true
	if ended:
		changed.emit()
	if left.is_empty() and _gaps.is_empty():
		queue_free()
		return
	_acc += delta
	if _acc >= TICK:
		_acc -= TICK
		tick()

## Um segundo de dano contínuo. Ignora a defesa.
func tick() -> void:
	var who := get_parent()
	var life := who.get_node("Stats") as Stats
	for kind: String in dps.keys():
		if life.is_dead:
			return
		var el := String(KINDS[kind].element)
		VFX.mark_hit_element(who, el)
		VFX.mark_hit_crit(who, false)
		VFX.mark_hit_dot(who)
		life.take_damage(life.past_defense(maxi(1, roundi(float(dps[kind]) * factor(who, el)))), null, false, el)
