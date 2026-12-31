extends "res://tools/check_ground.gd"
## Área no chão sem contorno: cada habilidade pinta a mancha irregular do
## tamanho da área de verdade, debaixo dos personagens.
##
##   APPDATA=<tmp> godot --headless --path . --script res://tools/check_ground_stain.gd -- --save-path=<tmp>/
##
## Em janela (sem --headless) mede também a mancha desenhada.

var DB: Node
var V: Node
var Art: Script
var Stain: Script

func _shock() -> void: pass
func _vapor() -> void: pass
func _cloud() -> void: pass
func _bush_areas() -> void: pass
func _water() -> void: pass

func _ice() -> void:
	DB = _g("SpellDB")
	V = _g("VFX")
	Art = load("res://scripts/abilities/area_art.gd")
	Stain = load("res://scripts/vfx/ground_stain.gd")
	await _bursts()
	await _zones()
	await _rings()
	if DisplayServer.get_name() != "headless":
		await _pixels()

func _stains() -> Array:
	return root.find_children("*", "Node2D", true, false).filter(func(n: Node) -> bool: return n.get_script() == Stain and not n.is_queued_for_deletion())

func _clean() -> void:
	for s in _stains():
		if is_instance_valid(s):
			s.get_parent().free()

func _below(s: Node2D) -> bool:
	return not s.z_as_relative and s.z_index < P.z_index

func _bursts() -> void:
	var bad := []
	var seen := 0
	for id: String in DB.all_ids():
		var sp: Dictionary = DB.get_spell(id).duplicate()
		if not sp.get("shape", "") in ["circle", "cone", "line", "scatter"] or not sp.has("theme"):
			continue
		seen += 1
		var falls: bool = sp.shape == "scatter"
		if falls:
			sp.radius = float(sp.hit_radius)
		Art.burst(P, sp, P.global_position, Vector2.LEFT, falls)
		var top := 0.0
		for i in 90:
			await process_frame
			for s in _stains():
				if s.get_parent().get("spell") == sp:
					top = maxf(top, s.radius)
					if not _below(s):
						bad.append(id + " por cima")
			if top >= float(sp.radius) - 0.5:
				break
		if absf(top - float(sp.radius)) > 0.5:
			bad.append("%s %.0f de %.0f" % [id, top, sp.radius])
		_clean()
	_check(seen >= 16 and bad.is_empty(), "%d impactos pintam a mancha até o raio que atingem %s" % [seen, bad])

func _zones() -> void:
	var bad := []
	var seen := {"zone": 0, "sigil": 0}
	for id: String in DB.all_ids():
		var sp: Dictionary = DB.get_spell(id)
		var script: Script = null
		if sp.has("zone") and sp.has("theme"):
			script = Zone
		elif sp.has("pulses") and sp.has("radius"):
			script = load("res://scripts/abilities/sigil.gd")
		if script == null:
			continue
		seen["zone" if script == Zone else "sigil"] += 1
		script.cast(P, sp, S, Vector2.LEFT, P.global_position)
		await _wait(3)
		var mine := _stains().filter(func(s: Node) -> bool: return s.get_parent().get_script() == script)
		if mine.size() != 1 or absf(mine[0].radius - mine[0].get_parent().radius) > 0.5 or not _below(mine[0]):
			bad.append(id)
		_clean()
	_check(seen.zone >= 13 and seen.sigil >= 8 and bad.is_empty(), "%d áreas que ficam no chão e %d selos têm a mancha do tamanho deles %s" % [seen.zone, seen.sigil, bad])

func _rings() -> void:
	var bad := []
	for pass_n in 2:
		for id: String in ["ground_slam", "frost_nova", "meteor_explosion", "chain_explosion", "holy_hammer", "heal_circle"]:
			V.spawn(id, P.global_position, {"radius": 80.0})
			await _wait(4)
			var mine := _stains().filter(func(s: Node) -> bool: return s.get_parent().get("effect_id") == id)
			if mine.size() != 1 or mine[0].radius > 80.5 or not _below(mine[0]):
				bad.append("%s %d" % [id, mine.size()])
			_clean()
	_check(bad.is_empty(), "as ondas de choque viram uma frente falhada, também na segunda vez %s" % [bad])

## Quanto da mancha é pintado: cheia por dentro, vazia fora, borda sem linha.
func _pixels() -> void:
	var box := SubViewport.new()
	box.size = Vector2i(320, 320)
	box.transparent_bg = true
	box.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(box)
	var bad := []
	for theme: String in Stain.EDGES:
		var holder := Node2D.new()
		holder.position = Vector2(160, 160)
		box.add_child(holder)
		var s: Node2D = Stain.under(holder, theme)
		s.paint(100.0, Color(1.0, 0.2, 0.2))
		await _wait(2)
		await RenderingServer.frame_post_draw
		var img := box.get_texture().get_image()
		var inside := [0, 0]
		var outside := 0
		var reach := []
		for turn in 90:
			var ray := Vector2.from_angle(TAU * turn / 90.0)
			var far := 0
			for r in range(4, 150):
				var on: bool = img.get_pixelv(Vector2i(holder.position + ray * r)).a > 0.05
				if on:
					far = r
				if r < 60:
					inside[int(on)] += 1
				elif r > 140 and on:
					outside += 1
			reach.append(far)
		var mean: float = reach.reduce(func(a: float, b: int) -> float: return a + b, 0.0) / 90.0
		var fill: float = float(inside[1]) / (inside[0] + inside[1])
		var ink := img.get_pixel(160, 160)
		if ink.r < ink.g * 2.0:
			bad.append(theme + " sem a cor da habilidade")
		if fill < 0.9 or outside > 0 or absf(mean - 100.0) > 12.0 or reach.max() - reach.min() < 8:
			bad.append("%s cheia %.2f, borda %.0f (%d a %d), fora %d" % [theme, fill, mean, reach.min(), reach.max(), outside])
		holder.free()
	box.queue_free()
	_check(bad.is_empty(), "a mancha cobre a área e termina, em média, no raio dela %s" % [bad])
