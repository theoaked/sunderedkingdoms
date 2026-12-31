extends Node2D
## Manchas que ficam no chão e reagem ao próximo elemento:
##   gelo    talento da Lança de Gelo, ou gelo numa poça: esfria e atrasa
##   poça    fogo no gelo, ou a reação Vapor: molha quem pisa
##   choque  raio numa poça ou em água rasa: fere e prende quem está na água
## `touch` é a entrada: todo golpe, projétil e área com elemento passa por ela.
## O gelo e o choque não atingem quem os fez; a poça molha o jogador também.
## Fogo no mato e chamas do chão ficam em states.gd.

const States := preload("res://scripts/combat/states.gd")
const BigMoment := preload("res://scripts/vfx/big_moment.gd")
const GROUP := "ground_patch"
## Manchas ao mesmo tempo; a mais antiga sai.
const MAX := 6
const TICK := 0.4
const FADE := 0.6
const PUDDLE_TIME := 5.0
const REFREEZE_TIME := 3.0
const ICE_SLOW := 0.75
## Parte do golpe a cada TICK, e quanto dura.
const SHOCK := {"pct": 0.1, "time": 2.4, "slow": 0.5, "radius": 72.0}
const COLORS := {
	"ice": {"fill": Color("a9dcf2b0"), "rim": Color("e8fbffe0"), "mark": Color("ffffffe0")},
	"puddle": {"fill": Color("3f78a894"), "rim": Color("274f78b8"), "mark": Color("bfe6ffc8")},
}

var kind := "ice"
var attacker: Node
var radius := 40.0
var left := 4.0
## Dano por TICK enquanto houver choque.
var shock := 0.0
var shock_left := 0.0
var _next := 0.0
var _age := 0.0
var _art: Texture2D
var _sparks: Array = []

## Põe (ou renova) uma mancha em `at`. null = ali não cabe.
static func lay(p_kind: String, p_attacker: Node, at: Vector2, p_radius: float, seconds: float) -> Node2D:
	var map := WorldManager.get_current_map() as Node2D
	# Água de verdade só recebe o choque.
	if map == null or (p_kind != "water") == (States.Footing.surface_at(at) == "water"):
		return null
	var p := _over(at, p_radius * 0.5, ["water"] if p_kind == "water" else ["ice", "puddle"])
	if p and p.kind != p_kind:
		p.turn(p_kind, seconds)
	if p == null:
		var all := _all()
		if all.size() >= MAX:
			all[0].queue_free()
			all[0].remove_from_group(GROUP)
		p = (load("res://scripts/combat/ground_patch.gd") as GDScript).new()
		p.kind = p_kind
		p.radius = p_radius
		p.left = seconds
		var layer := _layer(map)
		p.position = layer.to_local(at).round()
		layer.add_child(p)
	p.attacker = p_attacker
	p.left = maxf(p.left, seconds)
	if p_kind == "puddle":
		for fire in p.get_tree().get_nodes_in_group("ground_flames"):
			if fire.trail and fire.global_position.distance_to(at) <= p_radius:
				fire.queue_free()
	return p

## Por cima das bordas de grama do mundo aberto (relevo, em y 0) e por baixo
## dos avisos de golpe (EnemySwing, em y 0,02): ali o y decide a ordem.
static func _layer(map: Node2D) -> Node2D:
	if not map.y_sort_enabled:
		return BigMoment.ground_layer(map)
	var layer := map.get_node_or_null("GroundPatches") as Node2D
	if layer == null:
		layer = Node2D.new()
		layer.name = "GroundPatches"
		layer.z_index = -1
		layer.position.y = 0.01
		map.add_child(layer)
	return layer

static func _all() -> Array[Node]:
	return VFX.get_tree().get_nodes_in_group(GROUP).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())

## A mancha de um destes tipos que alcança o círculo.
static func _over(at: Vector2, reach: float, kinds: Array) -> Node2D:
	for p in _all():
		if p.kind in kinds and p.global_position.distance_to(at) <= p.radius + reach:
			return p
	return null

static func puddle_at(at: Vector2) -> bool:
	return _over(at, 0.0, ["puddle"]) != null

## Um elemento de quem joga tocou o chão. `damage` = dano do golpe; `covers`
## recorta a área (cone, faixa); vazio = o círculo todo.
static func touch(p_attacker: Node, element: String, damage: int, at: Vector2, reach := 0.0, covers := Callable()) -> void:
	if element not in ["fire", "ice", "lightning"] or not is_instance_valid(p_attacker) or not p_attacker.is_in_group("player"):
		return
	for p in _all():
		if p.global_position.distance_to(at) > p.radius + reach or covers.is_valid() and not covers.call(p.global_position):
			continue
		match [element, p.kind]:
			["fire", "ice"]: p.turn("puddle", PUDDLE_TIME)
			["ice", "puddle"]: p.turn("ice", REFREEZE_TIME)
			["lightning", "puddle"], ["lightning", "water"]: p.electrify(p_attacker, damage)
	if element == "fire":
		for zone in VFX.get_tree().get_nodes_in_group("ground_zone"):
			if zone.spell.get("flammable", false) and not zone.is_queued_for_deletion() \
					and zone.global_position.distance_to(at) <= zone.radius + reach and (not covers.is_valid() or covers.call(zone.global_position)):
				zone.explode()
	if element == "lightning" and States.Footing.surface_at(at) == "water" and _over(at, 0.0, ["water"]) == null:
		var sea := lay("water", p_attacker, at, SHOCK.radius, SHOCK.time)
		if sea:
			sea.electrify(p_attacker, damage)

func _ready() -> void:
	add_to_group(GROUP)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_paint()

## O gelo derrete ou a poça congela, no mesmo lugar.
func turn(p_kind: String, seconds: float) -> void:
	kind = p_kind
	left = seconds
	shock_left = 0.0
	_next = 0.0
	VFX.spawn("puff_small" if kind == "puddle" else "ice_shatter", global_position)
	_paint()

func electrify(p_attacker: Node, damage: int) -> void:
	var own := p_attacker.get_node_or_null("Stats") as Stats
	if shock_left <= 0.0:
		_next = 0.0
		shock = 0.0
		VFX.word(global_position, String(States.REACTIONS.charge), "charge")
		States.teach("charge")
		GameAudio.at("burst", global_position, -8)
	attacker = p_attacker
	shock = maxf(shock, damage * SHOCK.pct * (1.0 + (own.get_mod("react_power_pct") if own else 0.0)))
	shock_left = SHOCK.time
	left = maxf(left, SHOCK.time)

func _process(delta: float) -> void:
	left -= delta
	shock_left -= delta
	_next -= delta
	_age += delta
	if left <= 0.0:
		queue_free()
		return
	modulate.a = clampf(minf(left / FADE, _age / 0.2), 0.0, 1.0)
	if _next <= 0.0:
		_next = TICK
		_tick()
	if shock_left > 0.0 or not _sparks.is_empty():
		queue_redraw()

func _tick() -> void:
	_sparks = _bolts() if shock_left > 0.0 else []
	for n in get_tree().get_nodes_in_group("enemy"):
		if not (n is Node2D) or not n.has_node("Stats") or n.global_position.distance_to(global_position) > radius or Enemy.node_is_calm(n):
			continue
		if kind == "ice":
			States.apply(n, "cold", 1.5)
			_slow(n, ICE_SLOW)
			continue
		if kind == "puddle":
			States.apply(n, "wet", 1.5)
		if shock_left > 0.0 and (kind == "puddle" or States.in_water(n)):
			States._burst(attacker if is_instance_valid(attacker) else null, n, shock, "lightning")
			_slow(n, SHOCK.slow)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if kind == "puddle" and player and player.global_position.distance_to(global_position) <= radius:
		States.apply(player, "wet", 1.0)

## Não renova por cima de um atordoamento, que duraria o tempo da mancha.
func _slow(enemy: Node2D, factor: float) -> void:
	if enemy.has_method("apply_slow") and not (float(enemy.get("_slow_time")) > 0.0 and float(enemy.get("_slow_factor")) < factor - 0.01):
		enemy.apply_slow(factor, TICK + 0.15)

# --- Desenho -----------------------------------------------------------------

func _paint() -> void:
	_art = null
	if COLORS.has(kind):
		_art = _blob(int(radius), COLORS[kind], kind == "ice")
	queue_redraw()

## Mancha de borda irregular, em pixels inteiros: riscos no gelo, reflexos na poça.
static func _blob(r: int, c: Dictionary, ice: bool) -> Texture2D:
	var h := roundi(r * 0.8)
	var img := Image.create_empty(r * 2, h * 2, false, Image.FORMAT_RGBA8)
	var a := randf() * TAU
	var b := randf() * TAU
	for y in h * 2:
		for x in r * 2:
			var v := Vector2((x - r + 0.5) / r, (y - h + 0.5) / h)
			var angle := v.angle()
			# O gelo tem pontas; a poça, curvas largas.
			var edge := 0.86 + 0.07 * sin(angle * 3.0 + a) + (0.07 * absf(sin(angle * 5.5 + b)) if ice else 0.05 * sin(angle * 5.0 + b))
			var d := v.length() / edge
			if d <= 1.0:
				img.set_pixel(x, y, c.rim if d > 0.93 else c.fill)
	for i in 7 if ice else 4:
		var at := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 0.6
		var p := Vector2i(roundi(r + at.x * r), roundi(h + at.y * h))
		for j in randi_range(4, 9):
			var q := p + (Vector2i(j, -j / 2) if ice else Vector2i(j, 0))
			if Rect2i(Vector2i.ZERO, img.get_size()).has_point(q) and img.get_pixelv(q).a > 0.0:
				img.set_pixelv(q, c.mark)
	return ImageTexture.create_from_image(img)

## Raios curtos sobre a água, sorteados a cada tique.
func _bolts() -> Array:
	var out := []
	for i in 7:
		var from := Vector2.from_angle(randf() * TAU) * radius * 0.6 * sqrt(randf())
		var line := PackedVector2Array([from.round()])
		var way := randf() * TAU
		for j in 4:
			from += Vector2.from_angle(way + randf_range(-1.0, 1.0)) * randf_range(5.0, 10.0)
			line.append(from.round())
		if kind != "water" or States.Footing.surface_at(to_global(from)) == "water":
			out.append(line)
	return out

func _draw() -> void:
	if _art:
		draw_texture(_art, -(_art.get_size() / 2.0).round())
	for i in _sparks.size():
		# Cada um pisca no seu tempo.
		if sin(_age * 26.0 + i * 2.1) > -0.2:
			draw_polyline(_sparks[i], Color("9fdcff"), 2.0)
			draw_polyline(_sparks[i], Color("f4fdff"), 1.0)
