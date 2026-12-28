extends FinaleFight
## O Tesoureiro e a Guarda Sepulta (Casa dos Odres Vazios). Os mortos servem a
## quem paga: enquanto a escolta está livre, ele tem escudo. Cada ficha cai onde
## o jogador está e a guarda vai atrás dela.
##   1. Ficha no balcão de cobrança: a guarda faz fila e larga o patrão.
##   2. A prensa cunha sem parar: quebre-a enquanto recolhem uma ficha.
##   3. Pago adiantado, ninguém fica na fila: com a guarda no balcão, solte a
##      grade de entrega.
## Escolta toda caída também deixa o patrão só, até a próxima ficha.

const GOLD := Color(1.0, 0.8, 0.25)
const COUNTER := Vector2i(-4, 1)
const PRESS := Vector2i(4, -3)
const LEVER := Vector2i(1, 4)
const REACH := 2.3
const GUARDS := 3

enum Job { FREE, FETCH, QUEUE, CAGED }

var press_ok := true
var job := Job.FREE
var counter: QuestPoint
var press: QuestPoint
var lever: QuestPoint

var _job_left := 0.0
var _coin_in := 2.5
var _coin_at := Vector2i.ZERO
var _handful := 4.0
var _cage := 0.0
var _air := Node2D.new()

func phases() -> Array:
	return [0.66, 0.33]

func on_start() -> void:
	counter = add_point(center + COUNTER, "sol_counter", Lang.t("Cobrar"), Lang.t("Balcão de cobrança"), func(p: QuestPoint) -> void:
		p.rearm()
		say(Lang.t("Está escrito no tampo: “Pague aqui”. A guarda vem se a ficha cair perto.")))
	_air.z_index = 3
	_air.draw.connect(_draw_air)
	add_child(_air)
	_muster()
	shield(true)
	say(Lang.t("A escolta fecha em volta do Tesoureiro. Leve a próxima ficha até o balcão de cobrança."))

func on_phase(n: int) -> void:
	if n == 1:
		press_ok = false
		press = add_point(center + PRESS, "sol_press", Lang.t("Quebrar a prensa"), Lang.t("Prensa de fichas"), _break_press, 1.0)
		say(Lang.t("Ele puxa a alavanca da prensa. Quebre-a enquanto a guarda recolhe uma ficha."))
	else:
		# Quem passa direto pela segunda parte já encontra a prensa parada.
		if not press_ok and is_instance_valid(press):
			press.spend()
			press_ok = true
		lever = add_point(center + LEVER, "lever", Lang.t("Soltar a grade"), Lang.t("Grade de entrega"), _drop_gate)
		say(Lang.t("“Pago adiantado!” A guarda não fica mais na fila. Atraia-a ao balcão e solte a grade."))
	job = Job.FREE
	_coin_in = 1.5
	_free_guards()
	shield(true)

func on_shielded() -> void:
	_coin_in = minf(_coin_in, 1.5)

func on_end() -> void:
	_air.hide()
	# Ele não morre: larga a bolsa e se rende (o elenco o traz de volta).
	boss.enemy_id = "bolsa_fichas"
	say(Lang.t("A bolsa arrebenta. Os mortos olham para as próprias mãos e param. Ele se rende."))

func on_tick(delta: float) -> void:
	_cage = maxf(0.0, _cage - delta)
	if job != Job.FREE:
		_job_left -= delta
		if _job_left <= 0.0:
			if job == Job.CAGED:
				say(Lang.t("A grade sobe."))
				lever.rearm()
			job = Job.FREE
			_free_guards()
	elif is_shielded() and alive() == 0 and time > 1.0:
		say(Lang.t("A escolta caiu. O Tesoureiro procura outra ficha no bolso."))
		_coin_in = 6.0
		expose(6.0)
	_coin_in -= delta
	if _coin_in <= 0.0:
		_toss()
	_handful -= delta
	if _handful <= 0.0:
		_handful = 4.6 if phase == 0 else 3.8
		# Punhado de fichas em linha, na direção de quem luta.
		var to := Vector2(player_cell() - boss_cell())
		var end := boss_cell() + Vector2i((to.normalized() * 12.0).round()) if to.length() > 0.0 else boss_cell() + Vector2i.DOWN * 8
		warn(line(boss_cell(), end), 1.0, 0.8)
		if phase == 2:
			warn(ring(boss_cell(), 1.0, 2.5), 1.4, 0.9)
	_air.queue_redraw()

# ------------------------------------------------------------------ guarda

func _guards() -> Array:
	return minions.filter(func(m: Variant) -> bool: return is_instance_valid(m) and not m._dying)

## Ficha nova paga mais um turno: a escolta volta a ter três.
func _muster() -> void:
	minions = _guards()
	for i in GUARDS - minions.size():
		summon("guarda_sepulta", 1, {"cell": boss_cell() + Vector2i(i * 2 - 2, 1)})

func _free_guards() -> void:
	for g: Node2D in _guards():
		g.set_physics_process(true)

func _send_guards(at: Vector2i, next: Job, seconds: float) -> void:
	job = next
	_job_left = seconds
	for g: Node2D in _guards():
		g.grid_teleport(Grid.cell_to_world(Grid.nearest_free(at + Vector2i(randi_range(-1, 1), randi_range(0, 1)), g)))
		g.set_physics_process(false)

# ------------------------------------------------------------------ fichas

func counter_cell() -> Vector2i:
	return center + COUNTER

func _near_counter(c: Vector2i) -> bool:
	return Vector2(c - counter_cell()).length() <= REACH

func _toss() -> void:
	_coin_in = 5.5
	if job == Job.CAGED or not is_shielded():
		return
	_coin_at = player_cell()
	warn(disc(_coin_at, 1.5), 1.5, 0.9, {"color": GOLD, "landed": _landed})

func _landed(_hit: bool) -> void:
	if job == Job.CAGED or not is_shielded():
		return
	_muster()
	if _near_counter(_coin_at):
		if phase == 2:
			_send_guards(counter_cell(), Job.QUEUE, 4.5)
			say(Lang.t("A guarda está no balcão. Solte a grade!"))
		elif press_ok:
			_send_guards(counter_cell(), Job.QUEUE, 7.5)
			say(Lang.t("A ficha caiu no balcão. A guarda faz fila e larga o patrão."))
			expose(7.5)
		else:
			_send_guards(counter_cell(), Job.QUEUE, 5.5)
			say(Lang.t("A guarda recolhe a ficha. A prensa está sozinha!"))
	else:
		_send_guards(_coin_at, Job.FETCH, 4.5 if not press_ok else 2.0)
		if not press_ok:
			say(Lang.t("A guarda recolhe a ficha. A prensa está sozinha!"))

func _break_press(p: QuestPoint) -> void:
	if job == Job.FREE:
		p.rearm()
		say(Lang.t("A guarda segura seu braço. Espere ela ir atrás de uma ficha."))
		return
	press_ok = true
	say(Lang.t("A prensa se parte. Fichas novas rolam pelo chão e não valem nada."))
	if job != Job.QUEUE:
		_send_guards(center + PRESS, Job.QUEUE, 8.0)
	_job_left = 8.0
	expose(8.0)

func _drop_gate(p: QuestPoint) -> void:
	if job != Job.QUEUE:
		_cage = 0.8
		p.rearm()
		say(Lang.t("A grade desce sobre ninguém e volta a subir."))
		return
	job = Job.CAGED
	_job_left = 11.0
	_cage = 11.0
	say(Lang.t("A grade desce entre o Tesoureiro e a escolta. Cabe uma mão. Não cabe a guarda."))
	expose(11.0)

# ------------------------------------------------------------------ desenho

func _draw_air() -> void:
	var c := Grid.cell_to_world(counter_cell())
	var r := REACH * Grid.TILE
	# Área do balcão: é para onde a ficha deve ir.
	if is_shielded() and job == Job.FREE:
		for i in 12:
			_air.draw_arc(c, r, TAU * i / 12.0 + time * 0.4, TAU * (i + 0.6) / 12.0 + time * 0.4, 6, Color(GOLD, 0.75), 2.0)
	if _cage > 0.0:
		var drop := clampf((_job_left if job == Job.CAGED else _cage) * 6.0, 0.0, 1.0)
		for i in 9:
			var x := c.x - 72.0 + i * 18.0
			_air.draw_line(Vector2(x, c.y - 64.0 * drop), Vector2(x, c.y + 56.0), Color(0.22, 0.2, 0.28), 4.0)
			_air.draw_line(Vector2(x - 1, c.y - 64.0 * drop), Vector2(x - 1, c.y + 56.0), Color(0.62, 0.64, 0.74), 1.5)
		for y in [-60.0 * drop, 0.0, 52.0]:
			_air.draw_line(Vector2(c.x - 74.0, c.y + y), Vector2(c.x + 74.0, c.y + y), Color(0.45, 0.46, 0.56), 3.0)
	for w: Dictionary in warnings():
		if w.opts.get("color") != GOLD:
			continue
		# A ficha no ar, da mão dele até o chão.
		var t: float = 1.0 - w.left / w.delay
		var at := boss.position.lerp(Grid.cell_to_world(_coin_at), t) - Vector2(0, sin(t * PI) * 50.0 + 6.0)
		_air.draw_circle(at, 6.0, Color(0.35, 0.2, 0.05))
		_air.draw_circle(at, 5.0, GOLD)
		_air.draw_line(at - Vector2(0, 3), at + Vector2(0, 3), Color(0.6, 0.38, 0.08), 1.5)
	# A bolsa no cinto encolhe com a vida.
	if is_instance_valid(boss) and not boss._dying:
		var left := float(boss.stats.hp) / maxf(1.0, boss.stats.max_hp)
		var b := boss.position + Vector2(11, 3)
		_air.draw_circle(b, 3.0 + 5.0 * left, Color(0.24, 0.13, 0.06))
		_air.draw_circle(b, 2.0 + 5.0 * left, Color(0.62, 0.4, 0.2))
		_air.draw_line(b + Vector2(-3, -4), b + Vector2(3, -4), GOLD, 2.0)

# ------------------------------------------------------------------ teste

func auto_play(who: Node2D) -> void:
	if not is_shielded():
		return
	if job == Job.FREE:
		if not _near_counter(player_cell()):
			who._mover.teleport(Grid.cell_to_world(Grid.nearest_free(counter_cell() + Vector2i.DOWN, who)))
		return
	var p: QuestPoint = press if not press_ok else (lever if phase == 2 and job == Job.QUEUE else null)
	if p != null and p.can_interact() and p._progress < 0.0:
		who._mover.teleport(p.position)
		p.interact(who)
