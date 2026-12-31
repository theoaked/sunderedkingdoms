extends RefCounted
## A regra dos momentos grandes: o que acontece deixa marca em três lugares.
##  - quem estava ali: é empurrado e fica chamuscado; o corpo guarda a marca;
##  - a luz: um clarão pinta tudo em volta, de dia, de noite e em masmorra;
##  - o chão: cova, rachadura ou queimado nas cores do piso, por vários segundos.
##
## Um efeito de data/vfx.json vira momento com o campo `moment`:
##   {"light": [r, g, b], "strength": 1, "reach": 2.4, "time": 0.7,
##    "mark": "burn" (GroundMark.KINDS), "life": 14, "cracks": 9, "scar": "char" (SCARS),
##    "push": 9, "radius": 60 (se quem chama não disser), "replaces": [efeitos]}
## Só visual. Não muda dano, posição na grade nem tempo de nada.

const Mark := preload("res://scripts/vfx/ground_mark.gd")
const Tint := preload("res://scripts/visual/visual_tint.gd")
## Como fica quem foi atingido e o corpo de quem morreu: cor, fumaça e faísca.
const SCARS := {
	"char": {"tint": "574542", "body": "736161", "smoke": "332e3080", "spark": "ff8c29"},
	"smoulder": {"smoke": "332e3080", "spark": "ff8c29"},
	"frost": {"tint": "8fc8ff", "body": "9fd4ff", "smoke": "e4f6ff66", "spark": "ffffff"},
	"rot": {"tint": "8a62a8", "body": "8d7a9c", "smoke": "3a264a80", "spark": "b06cff"},
	"storm": {"tint": "7f8fb8", "body": "7c7f92", "smoke": "33333d80", "spark": "a8e4ff"},
}
## Zonas de recarga longa (ground_zone.gd), pelo tema do desenho.
const ZONES := {
	"flames": {"mark": "burn", "scar": "char"}, "arrows": {"mark": "burn", "scar": "char"},
	"smoke": {"mark": "rot", "scar": "rot"}, "shadows": {"mark": "rot", "scar": "rot"},
	"hands": {"mark": "rot", "scar": "rot"}, "corruption": {"mark": "rot", "scar": "rot"},
	"sparks": {"mark": "storm", "scar": "storm"}, "runes": {"mark": "storm"},
	"sunbeams": {"mark": "holy"}, "rocks": {"mark": "crush"}, "blades": {"mark": "crush"},
	"shields": {"mark": "crush"}, "petals": {"mark": "crush"}, "brambles": {"mark": "crush"}, "winds": {"mark": "crush"},
}
## Outro igual no mesmo lugar, antes disto, não repete (áreas que pulsam).
const REPEAT := 1.2
## Quem morre agora vira corpo só no fim da animação: a cicatriz espera por ele.
const SCAR_WAIT := 2.5

static var enabled := true
static var _recent: Array[Dictionary] = []

static func play(vfx: Node, id: String, spec: Dictionary, pos: Vector2, params: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_recent = _recent.filter(func(r: Dictionary) -> bool: return now - r.at < SCAR_WAIT and r.map == vfx.map_serial())
	var radius := float(params.get("radius", spec.get("radius", 60.0)))
	for r in _recent:
		if r.id == id and now - r.at < REPEAT and pos.distance_to(r.pos) < radius * 0.5:
			return
	_recent.append({"id": id, "at": now, "pos": pos, "radius": radius, "scar": String(spec.get("scar", "")), "map": vfx.map_serial()})
	var glow: Color = vfx.color_of(spec.get("light", [1, 0.9, 0.7]))
	vfx.moment_light().add(pos, radius * float(spec.get("reach", 2.4)) + 40.0, glow, float(spec.get("strength", 1.0)), float(spec.get("time", 0.7)))
	var mark := _ground(vfx, spec, pos, radius, params)
	# O fogo ilumina em volta até a última brasa apagar.
	if mark and spec.get("mark", "") == "burn":
		mark.shine(glow)
		vfx.moment_light().add(pos, mark.reach() * 1.5, glow, 0.5, 0.0, mark.glow)
	_subjects(vfx, spec, pos, radius)

## Zona que nasce em `pos` e dura `seconds`: a marca sobrevive a ela.
static func zone(vfx: Node, spell: Dictionary, pos: Vector2, radius: float, seconds: float, fire: Node2D = null) -> void:
	var spec: Dictionary = ZONES.get(String(spell.theme), {}).duplicate()
	if not enabled or spec.is_empty():
		return
	spec.merge({"light": spell.get("color", [1, 1, 1]), "strength": 0.6, "reach": 1.9, "time": 0.6, "life": seconds + 7.0, "cracks": 8, "push": 4})
	play(vfx, "zone_" + String(spell.theme), spec, pos, {"radius": radius, "fire": fire})

## Camada das marcas no mapa `map`: por cima do piso e sempre por baixo dos
## avisos de golpe (EnemySwing). No mundo aberto, que ordena por altura, é o y
## muito acima do mapa que a põe antes de tudo no mesmo z.
static func ground_layer(map: Node2D) -> Node2D:
	var layer := map.get_node_or_null("GroundMarks") as Node2D
	if layer == null:
		layer = Node2D.new()
		layer.name = "GroundMarks"
		if map.y_sort_enabled:
			layer.z_index = -1
			layer.position.y = -100000.0
		map.add_child(layer)
		map.move_child(layer, 0)
	return layer

static func _ground(vfx: Node, spec: Dictionary, pos: Vector2, radius: float, params: Dictionary) -> Mark:
	var surface: String = Mark.surface_at(pos)
	var parent: Node = vfx._layer("ground")
	if surface.is_empty() or parent == null:
		return null
	var mark := Mark.new()
	mark.fire = params.get("fire")
	mark.setup(radius, spec, params.get("debris", Color(0, 0, 0, 0)))
	# Antes do add_child: o _ready lê o piso de cada célula sob a marca.
	var floor_layer := ground_layer(parent)
	mark.position = floor_layer.to_local(pos).round()
	floor_layer.add_child(mark)
	# O próprio piso voa: torrões que caem e pedaços do que cobria a terra.
	for part in [[0, 30, 3.0], [2, 16, 2.0], [3, 18, 2.0]]:
		var c: Color = Mark.ink(surface, part[0])
		if c.a <= 0.0:
			continue
		var bits: CPUParticles2D = vfx.make_particles({
			"texture": "", "amount": part[1], "life": 0.75, "direction": "up", "spread": 62,
			"emission": "circle", "emission_radius": radius * 0.4, "speed": [70, 190], "gravity": [0, 430],
			"scale": [part[2] * 0.6, part[2] * 1.5], "scale_end": 0.8,
			"color": [c.r, c.g, c.b, 1], "color_end": [c.r, c.g, c.b, 0.9]}, {})
		bits.z_index = 5
		bits.add_to_group("vfx")
		parent.add_child(bits)
		bits.global_position = pos
		bits.emitting = true
		bits.finished.connect(bits.queue_free)
	return mark

static func _subjects(vfx: Node, spec: Dictionary, pos: Vector2, radius: float) -> void:
	var push := float(spec.get("push", 0.0))
	var scar := String(spec.get("scar", ""))
	var tree := vfx.get_tree()
	for who: Node in tree.get_nodes_in_group("enemy") + tree.get_nodes_in_group("dying"):
		if who is Node2D and who.global_position.distance_to(pos) <= radius:
			react(vfx, who, pos, push, scar)
	for corpse: Node in tree.get_nodes_in_group("corpse"):
		if not scar.is_empty() and corpse.global_position.distance_to(pos) <= radius:
			corpse.scar(scar)
	# Quem está perto e não foi atingido se firma contra o vento da pancada.
	var player := tree.get_first_node_in_group("player") as Node2D
	if player and player.global_position.distance_to(pos) <= radius * 2.2:
		var visual := player.get_node_or_null("Visual")
		if visual and visual.has_method("brace"):
			visual.brace(player.global_position - pos)

static func react(vfx: Node, who: Node2D, pos: Vector2, push: float, scar: String) -> void:
	var visual := who.get_node_or_null("Visual") as CanvasItem
	if visual == null:
		return
	if push > 0.0:
		vfx._knock(who, (who.global_position - pos).normalized(), push, 0.34)
	var hue := String(SCARS.get(scar, {}).get("tint", ""))
	if not hue.is_empty():
		var fade := visual.create_tween()
		fade.tween_method(func(k: float) -> void: Tint.put(visual, "scar", Color(hue).lerp(Color.WHITE, k)), 0.0, 1.0, 2.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		fade.tween_callback(func() -> void: Tint.drop(visual, "scar"))

## Cicatriz para um corpo que acaba de surgir em `pos` ("" se nenhuma).
static func scar_at(pos: Vector2) -> String:
	var now := Time.get_ticks_msec() / 1000.0
	for i in range(_recent.size() - 1, -1, -1):
		var r := _recent[i]
		if now - r.at < SCAR_WAIT and r.map == VFX.map_serial() and pos.distance_to(r.pos) <= r.radius:
			return r.scar
	return ""
