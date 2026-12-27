extends RefCounted
## Desenho das áreas (area_burst.gd) e das zonas no chão (ground_zone.gd).
## Os elementos saem de assets/vfx/area_props.png, feito por
## tools/build_area_art.py, sempre em escala 1: aumentar o raio põe mais
## elementos na área em vez de esticar os pixels.

const SHEET := "res://assets/vfx/area_props.png"
const CELL := Vector2(16, 24)
## Ordem das linhas do atlas (a mesma de build_area_art.THEMES).
const THEMES := ["blades", "shields", "sunbeams", "rocks", "petals", "arrows", "smoke", "shadows",
	"flames", "runes", "sparks", "hands", "corruption", "brambles", "winds", "flowers"]
const FPS := 8.0
## Efeito da biblioteca (data/vfx.json) que acompanha a explosão do tema.
const IMPACT := {
	"blades": "whirlwind", "shields": "ground_slam", "sunbeams": "holy_impact", "rocks": "ground_slam",
	"petals": "whirlwind", "arrows": "fire_explosion", "smoke": "caltrops_burst", "shadows": "shadow_burst",
	"flames": "fire_explosion", "runes": "arcane_impact", "sparks": "hit_lightning", "hands": "dark_impact",
	"corruption": "dark_impact", "brambles": "nature_burst", "winds": "whirlwind", "flowers": "heal_circle",
}
## Tempo da queda de um impacto espalhado.
const FALL := 0.2
const MIN_PROPS := 6
const MAX_PROPS := 34

static var _sheet: Texture2D

static func sheet() -> Texture2D:
	if _sheet == null and ResourceLoader.exists(SHEET):
		_sheet = load(SHEET)
	return _sheet

static func tint(spell: Dictionary) -> Color:
	var c: Array = spell.get("color", [1, 1, 1])
	return Color(c[0], c[1], c[2])

## Um elemento com os pés em `at`. `turn` gira em torno do centro.
static func prop(on: CanvasItem, theme: String, frame: int, at: Vector2, alpha := 1.0, turn := 0.0, grow := 1.0) -> void:
	var tex := sheet()
	var row := THEMES.find(theme)
	if tex == null or row < 0 or alpha <= 0.0:
		return
	var source := Rect2(Vector2(posmod(frame, 4), row) * CELL, CELL)
	if turn != 0.0:
		on.draw_set_transform(at, turn)
		on.draw_texture_rect_region(tex, Rect2(-CELL / 2, CELL), source, Color(1, 1, 1, alpha))
		on.draw_set_transform(Vector2.ZERO)
		return
	# `grow` < 1: o elemento ainda está brotando do chão.
	var h := roundf(CELL.y * clampf(grow, 0.0, 1.0))
	source.size.y = h
	at = at.round()
	on.draw_texture_rect_region(tex, Rect2(at + Vector2(-CELL.x / 2, 4 - h), Vector2(CELL.x, h)), source, Color(1, 1, 1, alpha))

## Pontos espalhados por igual no círculo (espiral de girassol), de trás para
## a frente: [posição, fase].
static func scatter(radius: float, theme: String) -> Array:
	var out := []
	var room := 330.0 if theme != "smoke" else 430.0
	var count := clampi(roundi(radius * radius / room), MIN_PROPS, MAX_PROPS)
	for i in count:
		var d := sqrt((i + 0.6) / count) * (radius - 9.0)
		var p := Vector2.from_angle(i * 2.39996 + 0.7) * d
		p += Vector2(fposmod(i * 7.31, 5.0) - 2.5, fposmod(i * 4.73, 5.0) - 2.5)
		out.append([p, i * 1.7])
	out.sort_custom(func(a, b): return a[0].y < b[0].y)
	return out

## Chão da zona + elementos. `beat` vai de 1 (pulso) a 0.
static func zone(on: CanvasItem, spell: Dictionary, radius: float, age: float, fade: float, beat: float, props: Array) -> void:
	var c := tint(spell)
	var theme := String(spell.theme)
	_ground(on, radius, c, fade, beat)
	var frame := int(age * FPS)
	if spell.get("follow", false):
		_orbit(on, theme, radius, age, fade, c)
		return
	match theme:
		"winds":
			_tornado(on, radius, age, fade, c)
			return
		"shields":
			var n := clampi(roundi(TAU * radius / 34.0), 8, 26)
			var ring := []
			for i in n:
				ring.append(Vector2.from_angle(TAU * i / n) * (radius - 8))
			ring.sort_custom(func(a, b): return a.y < b.y)
			for i in n:
				prop(on, theme, int(age * 5.0) + i, ring[i] + Vector2(0, 6), fade, 0.0, age * 5.0 - i * 0.05)
			return
		"petals":
			_mandala(on, radius, age, fade, c)
	for i in props.size():
		var at: Vector2 = props[i][0]
		var phase: float = props[i][1]
		# Os elementos nascem do centro para fora.
		var born := clampf((age - at.length() / 420.0) * 5.0, 0.0, 1.0)
		var alpha := fade
		if theme in ["sparks", "petals", "sunbeams"]:
			# Só parte deles aparece a cada momento.
			alpha *= clampf(sin(age * 5.0 + phase * 3.1) * 1.6 + 0.2, 0.0, 1.0)
		elif theme == "smoke":
			alpha *= 0.72
			at += Vector2(sin(age * 1.3 + phase) * 4.0, cos(age * 0.9 + phase) * 2.0)
		prop(on, theme, frame + int(phase * 2.0), at + Vector2(0, 6), alpha, 0.0, born)

static func _ground(on: CanvasItem, radius: float, c: Color, fade: float, beat: float) -> void:
	var edge := PackedVector2Array()
	for i in 41:
		var a := TAU * (i % 40) / 40.0
		edge.append(Vector2.from_angle(a) * (radius + sin(a * 5.0 + 1.3) * 1.6 + sin(a * 9.0) * 1.2))
	on.draw_colored_polygon(edge.slice(0, 40), Color(c.darkened(0.45), (0.2 + 0.08 * beat) * fade))
	on.draw_circle(Vector2.ZERO, radius * 0.62, Color(c.darkened(0.2), 0.12 * fade))
	on.draw_polyline(edge, Color(c, (0.5 + 0.35 * beat) * fade), 2.0)
	on.draw_arc(Vector2.ZERO, radius * (1.0 - beat * 0.7), 0, TAU, 40, Color(c, beat * 0.35 * fade), 1.5)

## Elementos girando ao redor do dono (zonas que o acompanham).
static func _orbit(on: CanvasItem, theme: String, radius: float, age: float, fade: float, c: Color) -> void:
	var n := clampi(roundi(radius / 13.0), 5, 9)
	var spin := age * 4.2
	for ring in [0.82, 0.45]:
		var count: int = n if ring > 0.5 else maxi(3, n / 2)
		var way := 1.0 if ring > 0.5 else -1.3
		for i in count:
			var a: float = spin * way + TAU * i / count
			var at: Vector2 = Vector2.from_angle(a) * radius * ring
			on.draw_arc(Vector2.ZERO, radius * ring, a - 0.5 * signf(way), a, 8, Color(c, 0.45 * fade), 3.0)
			# A lâmina aponta para onde corta; a runa fica em pé.
			prop(on, theme, int(age * FPS) + i, at, fade, a + (PI if way > 0.0 else 0.0) if theme == "blades" else 0.001)

static func _mandala(on: CanvasItem, radius: float, age: float, fade: float, c: Color) -> void:
	var line := Color(c, 0.55 * fade)
	for k in 2:
		var turn := age * (0.5 if k == 0 else -0.7)
		var r := radius * (0.94 if k == 0 else 0.6)
		var star := PackedVector2Array()
		for i in 9:
			star.append(Vector2.from_angle(turn + TAU * 3.0 * i / 8.0) * r)
		on.draw_polyline(star, line, 1.5)
	on.draw_arc(Vector2.ZERO, radius * 0.6, 0, TAU, 32, line, 1.5)

static func _tornado(on: CanvasItem, radius: float, age: float, fade: float, c: Color) -> void:
	for i in 5:
		var a := age * 5.0 + i * TAU / 5.0
		on.draw_arc(Vector2.ZERO, radius * (0.45 + 0.11 * i), a, a + 1.7, 14, Color(c, 0.5 * fade), 2.0)
	# Funil: anéis achatados que sobem e se alargam.
	for i in 11:
		var k := i / 10.0
		var sway := sin(age * 6.0 + k * 4.0) * 5.0 * k
		var w := lerpf(6.0, radius * 0.5, k * k)
		var at := Vector2(sway, 8.0 - k * 62.0)
		on.draw_set_transform(at, 0.0, Vector2(1.0, 0.34))
		on.draw_circle(Vector2.ZERO, w, Color(c.darkened(0.25), 0.2 * fade))
		var a := age * 11.0 + i * 0.9
		on.draw_arc(Vector2.ZERO, w, a, a + 3.6, 16, Color(c.lightened(0.45), 0.85 * fade), 3.0)
	on.draw_set_transform(Vector2.ZERO)
	for i in 4:
		var a := age * 7.0 + i * TAU / 4.0
		prop(on, "rocks", i, Vector2(cos(a) * radius * 0.5, sin(a) * radius * 0.2 - 6.0 - 9.0 * i), fade * 0.8, a)

## Explosão da forma da magia. Só visual.
static func burst(caster: Node, spell: Dictionary, center: Vector2, dir: Vector2, falling := false) -> void:
	var art := BurstArt.new()
	art.spell = spell
	art.dir = dir
	art.falling = falling
	art.z_index = 1
	caster.get_tree().current_scene.add_child(art)
	art.global_position = center

class BurstArt extends Node2D:
	const LIFE := 0.55
	var spell: Dictionary
	var dir := Vector2.RIGHT
	var falling := false
	var age := 0.0
	var _landed := false
	var _points: Array = []
	var _shape := "circle"
	var _reach := 64.0
	var _serial := 0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_serial = VFX.map_serial()
		_reach = float(spell.radius)
		_shape = String(spell.shape) if not falling else "circle"
		if not falling:
			_land()
		match _shape:
			"line":
				var half := float(spell.width) / 2.0 - 6.0
				var n := maxi(6, roundi(_reach / 13.0))
				for i in n:
					_points.append(dir * (_reach * (i + 0.7) / n) + dir.orthogonal() * half * sin(i * 2.4))
			"cone":
				var open := deg_to_rad(float(spell.angle)) / 2.0
				for ring in range(1, 5):
					var n := 1 + ring * 2
					for i in n:
						_points.append(dir.rotated(lerpf(-open, open, (i + 0.5) / n)) * _reach * (ring - 0.25) / 4.0)
			_:
				for p in load("res://scripts/abilities/area_art.gd").scatter(_reach, String(spell.theme)):
					_points.append(p[0])
		_points.sort_custom(func(a, b): return a.y < b.y)

	func _land() -> void:
		_landed = true
		var fx := String(IMPACT.get(String(spell.theme), ""))
		var at := global_position if _shape == "circle" else global_position + dir * _reach * 0.55
		VFX.spawn(fx, at, {"radius": _reach if _shape == "circle" else _reach * 0.4, "dir": dir})

	func _process(delta: float) -> void:
		age += delta
		if _serial != VFX.map_serial() or age >= LIFE + (FALL if falling else 0.0):
			queue_free()
			return
		if falling and not _landed and age >= FALL:
			_land()
		queue_redraw()

	func _draw() -> void:
		var art: Script = load("res://scripts/abilities/area_art.gd")
		var theme := String(spell.theme)
		var c := Color(spell.color[0], spell.color[1], spell.color[2])
		var t := age
		if falling:
			if t < FALL:
				var k := t / FALL
				draw_arc(Vector2.ZERO, _reach * k, 0, TAU, 24, Color(c, 0.6), 1.5)
				var at := Vector2(-30, -130) * (1.0 - k)
				draw_line(at, at + Vector2(-9, -40), Color(c, 0.5), 5.0)
				art.prop(self, theme, int(t * 20.0), at + Vector2(0, 4))
				return
			t -= FALL
		var front := clampf(t / 0.26, 0.0, 1.0) * _reach
		var fade := clampf((LIFE - t) / 0.25, 0.0, 1.0)
		match _shape:
			"line":
				var side := dir.orthogonal() * float(spell.width) / 2.0
				draw_colored_polygon(PackedVector2Array([-side * 0.5, dir * front - side, dir * (front + 8.0), dir * front + side, side * 0.5]),
					Color(c, 0.2 * fade))
				var crack := PackedVector2Array([Vector2.ZERO])
				for i in range(1, 9):
					crack.append(dir * front * i / 8.0 + dir.orthogonal() * (5.0 if i % 2 else -5.0))
				draw_polyline(crack, Color(c.darkened(0.6), 0.8 * fade), 4.0)
			"cone":
				var open := deg_to_rad(float(spell.angle)) / 2.0
				var fan := PackedVector2Array([Vector2.ZERO])
				for i in 15:
					fan.append(dir.rotated(lerpf(-open, open, i / 14.0)) * maxf(front, 2.0))
				draw_colored_polygon(fan, Color(c, 0.22 * fade))
				draw_arc(Vector2.ZERO, front, dir.angle() - open, dir.angle() + open, 20, Color(c.lightened(0.3), 0.9 * fade), 3.0)
			_:
				draw_circle(Vector2.ZERO, front, Color(c, 0.18 * fade))
				draw_arc(Vector2.ZERO, front, 0, TAU, 40, Color(c.lightened(0.3), 0.9 * fade), 3.0)
		for i in _points.size():
			var p: Vector2 = _points[i]
			var since: float = t - p.length() / _reach * 0.26
			if since < 0.0:
				continue
			art.prop(self, theme, int(since * 12.0) + i, p + Vector2(0, 6), fade, 0.0, since / 0.09)
