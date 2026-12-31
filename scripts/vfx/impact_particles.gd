extends RefCounted
## Partículas locais desenhadas pelo efeito dono. Cada trajetória é sorteada
## uma vez, sem consumir a sequência aleatória do combate nem criar nós.
const GRAVITY := 470.0
const FILINGS := [Color("ffffea"), Color("ffda74"), Color("ff9727"), Color("ff5f16"), Color("da3b13")]
const HOT := Color("fff5be")
const ORANGE := Color("ffa02e")
const COLD := Color("cb3911")
const ICE := Color("68ceff")
const GOLD := Color("ffd567")

var _style: String
var _glow: Texture2D
var _velocity := PackedVector2Array()
var _life := PackedFloat32Array()
var _phase := PackedFloat32Array()
var _floor := PackedFloat32Array()
var _delay := PackedFloat32Array()
var _spread: float
var duration := 0.0

func _init(config: Dictionary, params: Dictionary, glow: Texture2D) -> void:
	_style = config.style
	_glow = glow
	_spread = float(config.get("spread", 14.0))
	if config.get("area", false):
		_spread = clampf(float(params.get("radius", _spread)), 18.0, 96.0)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var dir: Vector2 = params.get("dir", Vector2.ZERO)
	var speed := float(config.get("speed", 1.0))
	var count := int(config.count)
	if _style == "lightning":
		if params.get("chain_jump", false):
			count = int(config.jump_count)
		_init_filings(rng, count)
		return
	for i in count:
		var angle := rng.randf_range(0.0, TAU)
		var velocity := Vector2(rng.randf_range(-105, 105) + dir.x * 26, -rng.randf_range(18, 121)) * speed
		var life := rng.randf_range(0.44, 0.8)
		match _style:
			"embers":
				velocity = Vector2(rng.randf_range(-50, 50), -rng.randf_range(25, 68)) * speed
			"healing":
				life = rng.randf_range(0.56, 0.94)
			"ward":
				angle = i * TAU / int(config.count) + rng.randf_range(-0.2, 0.2)
				life = rng.randf_range(0.22, 0.42)
			"metal":
				life *= 0.62
		_velocity.append(velocity)
		_life.append(life)
		_phase.append(angle)
		_floor.append(rng.randf_range(7.0, 19.0))
		duration = maxf(duration, life)

# Densidade maior perto do impacto e algumas limalhas de longo alcance.
func _init_filings(rng: RandomNumberGenerator, count: int) -> void:
	for i in count:
		var vx := rng.randf_range(-1, 1) * rng.randf_range(64, 161)
		_velocity.append(Vector2(vx, -rng.randf_range(17, 136)))
		_floor.append(rng.randf_range(6, 32))
		_delay.append(rng.randf_range(0, 0.065))
		_life.append(rng.randf_range(0.39, 0.92))
		duration = maxf(duration, _delay[i] + _life[i])

func draw(canvas: Node2D, time: float) -> void:
	for i in _life.size():
		var age := time - (_delay[i] if _style == "lightning" else 0.0)
		var t := age / _life[i]
		if t < 0.0 or t >= 1.0:
			continue
		if _style == "lightning":
			_draw_fragment(canvas, i, age, t, minf(1.0, (1.0 - t) * 4.0))
			continue
		var a := 1.0 - smoothstep(0.62, 1.0, t)
		var phase := _phase[i]
		var v := _velocity[i]
		match _style:
			"healing":
				var p := Vector2(cos(phase + t * 2.3) * _spread, sin(phase) * _spread * 0.42 + 9 - t * 41)
				var pulse := sin(PI * t)
				var size := 1.0 + pulse * (2.0 if i % 3 == 0 else 0.5)
				_halo(canvas, p, GOLD, 10, pulse * 0.54)
				canvas.draw_line(p - Vector2.RIGHT * size, p + Vector2.RIGHT * size, Color(GOLD, pulse))
				canvas.draw_line(p - Vector2.DOWN * size, p + Vector2.DOWN * size, Color(HOT, pulse))
			"embers":
				var p := v * time + Vector2(sin(phase + time * 11) * 4, -time * time * 20)
				_spark(canvas, p, Vector2(0, 1.6), t, a)
			"ward":
				var normal := Vector2.from_angle(phase)
				var p := Vector2(0, -3) + normal * (_spread + 9 * (1.0 - (1.0 - t) ** 2))
				_shard(canvas, p, phase + t * 3.0, 4.0 * a, a)
			_:
				_draw_fragment(canvas, i, time, t, a)

func _draw_fragment(canvas: Node2D, i: int, time: float, t: float, a: float) -> void:
	var electric := _style == "lightning"
	var gravity := 475.0 if electric else GRAVITY
	var v := _velocity[i]
	var p := v * time + Vector2.DOWN * (0.5 * gravity * time * time)
	v.y += gravity * time
	# Depois da primeira colisão perde velocidade lateral e quica uma vez.
	if p.y > _floor[i]:
		var speed := sqrt(_velocity[i].y ** 2 + 2.0 * gravity * _floor[i])
		var after := time - (speed - _velocity[i].y) / gravity
		v.y = -speed * (0.42 if electric else 0.38) + gravity * after
		p.y = _floor[i] + minf(0, after * (v.y - 0.5 * gravity * after))
		var drag := 0.60 if electric else 0.65
		p.x -= after * v.x * drag
		v.x *= 1.0 - drag
		if p.y >= _floor[i]:
			v.y = 0
	if electric:
		var heat: Color = FILINGS[int(t * FILINGS.size())]
		var tail := -v * (0.057 * (1.0 - t))
		_halo(canvas, p, heat, 7, 0.65 * a)
		canvas.draw_line(p, p + tail, Color(1.0, 0.44, 0.094, 0.84 * a), 1.0)
		canvas.draw_rect(Rect2(p.round(), Vector2.ONE), Color(heat, a))
		return
	if _style == "ice":
		_shard(canvas, p, _phase[i] + time * 8, (1.0 - t) * (4 + i % 5), a)
	else:
		_spark(canvas, p, -v * (0.045 * (1.0 - t)), t, a)

func _spark(canvas: Node2D, p: Vector2, tail: Vector2, t: float, a: float) -> void:
	var heat := HOT.lerp(ORANGE, minf(1, t * 2.5)).lerp(COLD, smoothstep(0.38, 0.92, t))
	_halo(canvas, p, heat, 7, 0.65 * a)
	canvas.draw_line(p, p + tail, Color(heat.lerp(COLD, 0.45), a), 1.0)
	canvas.draw_rect(Rect2(p.round(), Vector2.ONE), Color(heat, a))

func _shard(canvas: Node2D, p: Vector2, angle: float, size: float, a: float) -> void:
	var axis := Vector2.from_angle(angle)
	var tip := p + axis * size
	canvas.draw_line(p, tip, Color(ICE, a), 2.2)
	canvas.draw_line(p + axis.orthogonal(), tip, Color(0.9, 1, 1, a), 1.0)

func _halo(canvas: Node2D, p: Vector2, tint: Color, size: float, a: float) -> void:
	var extent := Vector2.ONE * size
	canvas.draw_texture_rect(_glow, Rect2(p - extent * 0.5, extent), false, Color(tint, a))
