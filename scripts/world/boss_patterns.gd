extends Node2D
## Golpes próprios dos chefes de masmorra. Cada chefe tem dois (`PATTERNS`, a
## chave é o `enemy_id`), criados pelo BossBehavior no mapa, em (0, 0).
##
## Ritmo: o primeiro golpe aparece sozinho, depois o segundo sozinho; daí em
## diante se alternam. Abaixo de MIX_BELOW da vida um puxa o outro.
## Todo golpe avisa antes no chão (GroundWarnings) e o chefe para enquanto o
## prepara: é a hora de bater em quem não está no perigo.
##
## Um golpe novo = uma função `_nome()` que agenda avisos com `_warn` e
## `_after`, e uma linha em PATTERNS. `power` multiplica o golpe comum.

const Warnings := preload("res://scripts/combat/ground_warnings.gd")
const States := preload("res://scripts/combat/states.gd")
const REST := 6.5
const FIRST := 5.0
const MIX_BELOW := 0.45
const RANGE := 420.0
## Meia largura da sala considerada, em células, em volta do ponto do chefe.
const ROOM := Vector2i(13, 10)

## chefe: os dois golpes, na ordem em que são ensinados.
const PATTERNS := {
	"raiz_mae": ["roots_close", "roots_chase"],
	"capataz_pedra_negra": ["cave_in", "carts"],
	"bispo_ossudo": ["cross", "mass"],
	"barao_corvo": ["charge", "snares"],
	"capitao_afogado": ["tide", "anchor"],
	"rei_sem_nome": ["rings", "verdict"],
	"rainha_escorpia": ["burrow", "venom"],
	"arquilich_gelido": ["frost_board", "spokes"],
	"wyrm_branco": ["breath", "flight"],
	"coracao_estrela": ["meteors", "gravity"],
	"arauto_cinzas": ["ash_wall", "eclipse"],
	"necromancer": ["graves", "shadow_swap"],
	"skeleton_warrior": ["leap", "whirl"],
}
## golpe: [nome, o que fazer], ditos na primeira vez de cada luta.
static var TEXTS := Lang.dict({
	"roots_close": ["Abraço de Raízes", "as raízes fecham a sala: fique perto dela."],
	"roots_chase": ["Raízes Famintas", "elas brotam onde você pisa: não pare."],
	"cave_in": ["Desabamento", "saia de baixo das sombras."],
	"carts": ["Vagonetes", "três trilhos, um depois do outro: passe para o que já correu."],
	"cross": ["Sinal da Cruz", "primeiro reto, depois na diagonal."],
	"mass": ["Missa dos Ossos", "só o círculo claro é seguro."],
	"charge": ["Investida do Corvo", "saia da linha: se ele errar, fica tonto."],
	"snares": ["Armadilhas do Barão", "os dentes de ferro ficam no chão."],
	"tide": ["Maré Cheia", "passe pela abertura da onda."],
	"anchor": ["Âncora", "ela puxa em linha: depois do puxão, afaste-se."],
	"rings": ["Anéis do Sepulcro", "dentro, fora, dentro."],
	"verdict": ["Sentença", "a marca segue você: leve-a para longe e saia."],
	"burrow": ["Areia Viva", "ela some e sai onde o chão se marca."],
	"venom": ["Chuva de Ferrões", "três leques: fique entre eles."],
	"frost_board": ["Tabuleiro de Gelo", "troque de casa quando a primeira metade cair."],
	"spokes": ["Roda Glacial", "os raios giram: ande junto com eles."],
	"breath": ["Sopro Branco", "o sopro varre a sala: corra para o lado que já passou."],
	"flight": ["Queda do Wyrm", "ele cai em cima de você e estilhaça em volta."],
	"meteors": ["Chuva de Estrelas", "onde cai, o chão queima."],
	"gravity": ["Colapso", "ele puxa e explode: corra para fora."],
	"ash_wall": ["Muro de Cinzas", "a linha vira fogo e divide a sala."],
	"eclipse": ["Eclipse", "dois círculos claros, um de cada vez."],
	"graves": ["Mãos da Cova", "mãos saem do chão e prendem."],
	"shadow_swap": ["Passo Sombrio", "ele some e aparece atrás de você."],
	"leap": ["Salto do Guarda", "saia de onde ele vai cair."],
	"whirl": ["Giro de Osso", "o segundo giro é mais largo que o primeiro."],
})

var boss: Enemy
var home := Vector2i.ZERO
## Quantos golpes já saíram, por nome (testes e aulas).
var done := {}
## O golpe em curso ("" = nenhum).
var current := ""

var _marks := Warnings.new()
var _next := FIRST
var _turn := 0
var _queue: Array = []       # {left, call}
var _hazards: Array = []     # {cells, left, power, state, root, color, gap}
var _hold := 0.0
var _held := false
var _hidden := false

static func has_for(id: String) -> bool:
	return PATTERNS.has(id)

func setup(who: Enemy) -> void:
	boss = who
	home = Grid.world_to_cell(who.global_position)

func _ready() -> void:
	add_to_group("boss_patterns")
	z_index = 0
	add_child(_marks)
	boss.tree_exiting.connect(queue_free)
	boss.stats.died.connect(stop)

func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D

func _at() -> Vector2i:
	return Grid.cell_of(_player())

func _from() -> Vector2i:
	return Grid.cell_of(boss)

func is_mixing() -> bool:
	return boss.stats.hp < boss.stats.max_hp * MIX_BELOW

## Desfaz tudo o que estava preparado.
func stop() -> void:
	_marks.clear()
	_queue.clear()
	_hazards.clear()
	current = ""
	_release()
	_show()
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or not boss.is_in_group("enemy"):
		return
	var player := _player()
	if player == null or player.stats.is_dead or player.global_position.distance_to(boss.global_position) > RANGE * 1.5:
		if current or not _hazards.is_empty():
			stop()
		_next = FIRST
		return
	_marks.tick(delta, _land)
	for job: Dictionary in _queue.duplicate():
		job.left -= delta
		if job.left <= 0.0:
			_queue.erase(job)
			job.call.call()
	_burn(delta)
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0:
			_release()
	if current:
		if _marks.items.is_empty() and _queue.is_empty():
			current = ""
			_release()
			_next = 0.7 if is_mixing() and _turn % 2 == 1 else REST * (0.8 if is_mixing() else 1.0)
		return
	if not boss._engaged or player.global_position.distance_to(boss.global_position) > RANGE:
		return
	if not boss.is_physics_processing() or boss.is_moving() or boss.is_stunned() or (boss.swing and boss.swing.busy()):
		return
	_next -= delta
	if _next <= 0.0:
		play(_turn % 2)
		_turn += 1

## Começa o golpe `i` (0 ou 1) deste chefe.
func play(i: int) -> void:
	current = PATTERNS[boss.enemy_id][i]
	var p: Array = TEXTS[current]
	done[current] = int(done.get(current, 0)) + 1
	if done[current] == 1:
		EventBus.toast_requested.emit("%s: %s" % [p[0], p[1]])
	GameAudio.at("roar", boss.global_position, -6, 1.1)
	call("_" + current)

# ------------------------------------------------------------------ peças

func _after(seconds: float, what: Callable) -> void:
	_queue.append({"left": seconds, "call": what})

func _warn(cells: Array, delay: float, power: float, opts := {}) -> void:
	var here := cells.filter(func(c: Vector2i) -> bool: return absi(c.x - home.x) <= ROOM.x and absi(c.y - home.y) <= ROOM.y)
	_marks.add(here, delay, power, opts)

func _land(w: Dictionary) -> void:
	var player := _player()
	var hit: bool = w.power > 0.0 and Grid.cell_of(player) in w.cells
	if w.power > 0.0:
		VFX.screen_shake(2.0, 0.15)
		GameAudio.at("heavy", boss.global_position, -5, .8)
		var fx := String(w.opts.get("fx", ""))
		if not fx.is_empty():
			for c: Vector2i in w.cells.slice(0, 200):
				if (c.x * 7 + c.y * 3) % maxi(1, w.cells.size() / 12) == 0:
					VFX.spawn(fx, Grid.cell_to_world(c), {"radius": 24.0})
	if hit:
		boss.strike(player, roundi(boss.attack_damage * w.power), true)
	for ally in get_tree().get_nodes_in_group("ally"):
		if w.power > 0.0 and ally.has_node("Stats") and Grid.cell_of(ally) in w.cells:
			ally.get_node("Stats").take_damage(roundi(boss.attack_damage * w.power), boss)
	if w.opts.has("landed"):
		w.opts.landed.call(hit and not player.stats.invulnerable)

## Chão que continua perigoso: {power por toque, state, root}.
func _leave(cells: Array, seconds: float, power: float, opts := {}) -> void:
	_hazards.append({"cells": cells.filter(func(c: Vector2i) -> bool: return Grid.is_walkable(c)), "left": seconds, "power": power,
		"state": opts.get("state", ""), "root": opts.get("root", 0.0), "color": opts.get("color", Warnings.COLOR), "gap": 0.0, "once": opts.get("once", false)})
	queue_redraw()
	if opts.get("state", "") == "burning":
		_glow(_hazards[-1])

## O fogo do chefe clareia a sala até apagar: uma luz a cada poucos quadrados.
func _glow(h: Dictionary) -> void:
	var lit: Array[Vector2i] = []
	for c: Vector2i in h.cells:
		if lit.all(func(o: Vector2i) -> bool: return maxi(absi(o.x - c.x), absi(o.y - c.y)) >= 4):
			lit.append(c)
			VFX.moment_light().add(Vector2(c * Grid.TILE) + Vector2.ONE * Grid.TILE * 0.5, 88.0, h.color, 0.4, 0.0,
				func() -> float: return clampf(h.left / 0.4, 0.0, 1.0) if _hazards.any(is_same.bind(h)) else 0.0)

func _burn(delta: float) -> void:
	if _hazards.is_empty():
		return
	var player := _player()
	var here := Grid.cell_of(player)
	for h: Dictionary in _hazards.duplicate():
		h.left -= delta
		h.gap -= delta
		if h.left <= 0.0:
			_hazards.erase(h)
			continue
		if h.gap <= 0.0 and here in h.cells and not player.stats.invulnerable:
			h.gap = 0.9
			player.stats.take_damage(maxi(1, roundi(boss.attack_damage * h.power)), boss)
			if h.state:
				States.apply(player, h.state, 3.0, maxf(1.0, boss.attack_damage * 0.08))
			if h.root > 0.0 and player.ailments:
				player.ailments.root(h.root)
			if h.once:
				h.cells.erase(here)
	queue_redraw()

func hazard_cells() -> Array:
	var out := []
	for h: Dictionary in _hazards:
		out.append_array(h.cells)
	return out

func _draw() -> void:
	for h: Dictionary in _hazards:
		var c: Color = h.color
		for cell: Vector2i in h.cells:
			var at := Vector2(cell * Grid.TILE) + Vector2.ONE * Grid.TILE * 0.5
			if h.once:
				# Dentes de armadilha.
				draw_arc(at, 10.0, 0, TAU, 16, Color(0.08, 0.06, 0.08, 0.9), 4.0)
				for i in 8:
					var d := Vector2.from_angle(TAU * i / 8.0)
					draw_line(at + d * 10.0, at + d * 4.0, c, 2.0)
			else:
				draw_rect(Rect2(at - Vector2.ONE * 15.0, Vector2.ONE * 30.0), Color(c, 0.22 + 0.1 * sin(h.left * 9.0 + cell.x)))
				draw_rect(Rect2(at - Vector2.ONE * 15.0, Vector2.ONE * 30.0), Color(c, 0.7), false, 1.0)

## O chefe fica parado preparando o golpe.
func _stand(seconds: float) -> void:
	_hold = maxf(_hold, seconds)
	if not _held:
		_held = true
		boss.set_physics_process(false)

func _release() -> void:
	_hold = 0.0
	if _held and is_instance_valid(boss):
		boss.set_physics_process(true)
	_held = false

func _hide() -> void:
	_hidden = true
	boss.stats.invulnerable = true
	boss.modulate.a = 0.0

func _show() -> void:
	if _hidden and is_instance_valid(boss):
		boss.stats.invulnerable = false
		boss.modulate.a = 1.0
	_hidden = false

func _move_to(cell: Vector2i) -> void:
	boss.grid_teleport(Grid.cell_to_world(Grid.nearest_free(cell, boss)))

func _room() -> Array:
	var out := []
	for y in range(-ROOM.y, ROOM.y + 1):
		for x in range(-ROOM.x, ROOM.x + 1):
			out.append(home + Vector2i(x, y))
	return out

## Passos andando (a grade não tem diagonal).
func _steps(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

func _disc(at: Vector2i, r: float) -> Array:
	return FinaleFight.disc(at, r)

## Raio reto a partir do chefe, em graus.
func _ray(degrees: float, reach := 12) -> Array:
	var from := _from()
	var to := from + Vector2i((Vector2.from_angle(deg_to_rad(degrees)) * reach).round())
	return FinaleFight.line(from, to, 0)

func _angle() -> float:
	return rad_to_deg(Vector2(_at() - _from()).angle())

const SAFE := {"color": Color(0.75, 0.95, 1.0)}

# ------------------------------------------------------------------ golpes

## Três faixas, de fora para dentro: sobra o meio, junto dela.
func _roots_close() -> void:
	_stand(2.9)
	var at := _from()
	for i in 3:
		var inner: float = [8.0, 5.0, 2.6][i]
		var outer: float = [22.0, 8.0, 5.0][i]
		_after(i * 0.7, func() -> void: _warn(FinaleFight.ring(at, inner, outer), 1.3, 1.4, {"fx": "heavy_blow", "color": Color(0.75, 0.5, 0.2)}))

func _roots_chase() -> void:
	for i in 6:
		_after(i * 0.45, func() -> void: _warn(_disc(_at(), 1.0), 0.75, 1.1, {"fx": "heavy_blow", "color": Color(0.75, 0.5, 0.2)}))

func _cave_in() -> void:
	_stand(1.2)
	for wave in 2:
		_after(wave * 1.1, func() -> void:
			var cells := _disc(_at(), 1.5)
			for i in 6:
				cells.append_array(_disc(_from() + Vector2i(randi_range(-8, 8), randi_range(-6, 6)), 1.5))
			_warn(cells, 1.1, 1.4, {"fx": "heavy_blow"}))

func _carts() -> void:
	_stand(1.0)
	var y := _at().y
	for i in 3:
		var row: int = y + [0, -2, 2][i]
		_after(i * 0.8, func() -> void:
			var cells := []
			for x in range(-ROOM.x, ROOM.x + 1):
				cells.append(Vector2i(home.x + x, row))
				cells.append(Vector2i(home.x + x, row + 1))
			_warn(cells, 1.0, 1.5, {"fx": "heavy_blow"}))

func _cross() -> void:
	_stand(2.4)
	for step in 2:
		_after(step * 1.3, func() -> void:
			var cells := {}
			for i in 4:
				for c: Vector2i in FinaleFight.line(_from(), _from() + Vector2i((Vector2.from_angle(TAU * i / 4.0 + step * PI / 4.0) * 12.0).round()), 1):
					cells[c] = true
			_warn(cells.keys(), 1.3, 1.5, {"color": Color(0.95, 0.9, 0.6)}))

func _mass() -> void:
	_stand(2.4)
	var spots := _room().filter(func(c: Vector2i) -> bool:
		return Grid.is_walkable(c) and _steps(c, _at()) in [3, 4, 5] and Grid.has_line_of_sight(_at(), c))
	var safe: Vector2i = spots.pick_random() if not spots.is_empty() else _at()
	_warn(_disc(safe, 1.6), 2.2, 0.0, SAFE)
	var danger := _room().filter(func(c: Vector2i) -> bool: return Vector2(c - safe).length() > 1.6)
	_warn(danger, 2.2, 1.7, {"color": Color(0.7, 0.4, 0.9)})

func _charge() -> void:
	_stand(3.2)
	var from := _from()
	var way := Vector2(_at() - from).normalized()
	var end := from
	for i in range(1, 11):
		var c := from + Vector2i((way * i).round())
		if not Grid.is_walkable(c):
			break
		end = c
	_warn(FinaleFight.line(from, end, 1), 1.0, 1.7, {"landed": func(hit: bool) -> void:
		_move_to(end)
		if hit:
			_release()
		else:
			# Errou: fica tonto e aberto.
			VFX.spawn("daze", boss.global_position, {"target": boss, "duration": 1.8})
			boss.stats.add_timed_modifier({"damage_reduction_pct": -0.3}, 1.8)})

func _snares() -> void:
	_stand(1.0)
	var cells := [_at()]
	var spots := _room().filter(func(c: Vector2i) -> bool: return Grid.is_walkable(c) and Grid.cell_distance(c, _at()) in [1, 2, 3, 4])
	spots.shuffle()
	for c: Vector2i in spots:
		if cells.all(func(o: Vector2i) -> bool: return Grid.cell_distance(o, c) > 1):
			cells.append(c)
		if cells.size() == 9:
			break
	_warn(cells, 0.9, 0.0, {"landed": func(_h: bool) -> void: _leave(cells, 12.0, 0.6, {"root": 1.0, "once": true, "color": Color(0.8, 0.8, 0.85)})})

func _tide() -> void:
	_stand(1.2)
	var gap := clampi(_at().y + [-3, 3].pick_random(), home.y - ROOM.y + 2, home.y + ROOM.y - 2)
	var side: int = [-1, 1].pick_random()
	for i in 9:
		_after(i * 0.28, func() -> void:
			var cells := []
			for x in 3:
				for y in range(home.y - ROOM.y, home.y + ROOM.y + 1):
					if absi(y - gap) > 1:
						cells.append(Vector2i(home.x + side * (ROOM.x - i * 3 - x), y))
			_warn(cells, 1.3, 1.4, {"color": Color(0.35, 0.65, 1.0)}))

func _anchor() -> void:
	_stand(2.6)
	_warn(FinaleFight.line(_from(), _from() + Vector2i((Vector2(_at() - _from()).normalized() * 11.0).round()), 0), 0.9, 0.5, {"landed": func(hit: bool) -> void:
		var player := _player()
		var gap := Grid.cell_of(player) - _from()
		if hit:
			player.start_dash(maxi(1, maxi(absi(gap.x), absi(gap.y)) - 1), 14.0, false, -gap.sign())
		_after(0.25, func() -> void: _warn(_disc(_from(), 3.0), 1.2, 1.7))})

func _rings() -> void:
	_stand(3.4)
	var at := _from()
	for i in 3:
		_after(i * 1.0, func() -> void:
			_warn(_disc(at, 3.2) if i % 2 == 0 else FinaleFight.ring(at, 3.2, 9.0), 1.1, 1.4, {"color": Color(0.95, 0.8, 0.4)}))

func _verdict() -> void:
	for i in 5:
		_after(i * 0.4, func() -> void: _warn(_disc(_at(), 2.0), 0.4, 0.0, {"color": Color(0.95, 0.8, 0.4)}))
	_after(2.0, func() -> void:
		var at := _at()
		_warn(_disc(at, 2.4), 0.95, 1.9, {"landed": func(_h: bool) -> void: _leave(_disc(at, 1.5), 7.0, 0.35, {"color": Color(0.6, 0.4, 0.8)})}))

func _burrow() -> void:
	_stand(3.0)
	VFX.spawn("heavy_blow", boss.global_position)
	_hide()
	_after(1.0, func() -> void:
		var at := _at()
		_warn(_disc(at, 2.0), 1.1, 1.8, {"fx": "heavy_blow", "color": Color(0.95, 0.75, 0.35), "landed": func(_h: bool) -> void:
			_move_to(at)
			_show()
			VFX.spawn("heavy_blow", boss.global_position)}))

func _venom() -> void:
	_stand(1.3)
	var aim := _angle()
	var cells := {}
	for off in [-50, -25, 0, 25, 50]:
		for c: Vector2i in _ray(aim + off, 11):
			cells[c] = true
	_warn(cells.keys(), 1.15, 1.3, {"color": Color(0.55, 0.95, 0.3), "landed": func(hit: bool) -> void:
		if hit:
			States.apply(_player(), "poisoned", 4.0, maxf(1.0, boss.attack_damage * 0.08))})
	_after(1.4, func() -> void: _warn(_ray(_angle() - 12) + _ray(_angle() + 12), 0.9, 1.1, {"color": Color(0.55, 0.95, 0.3)}))

func _frost_board() -> void:
	_stand(2.5)
	for step in 2:
		_after(step * 1.1, func() -> void:
			_warn(_room().filter(func(c: Vector2i) -> bool: return posmod(floori(c.x / 2.0) + floori(c.y / 2.0), 2) == step), 1.2, 1.4, {"color": Color(0.55, 0.9, 1.0)}))

func _spokes() -> void:
	_stand(3.6)
	var start := _angle() + 20.0
	for i in 5:
		_after(i * 0.6, func() -> void:
			var cells := {}
			for arm in 4:
				for c: Vector2i in _ray(start + arm * 90.0 + i * 18.0, 12):
					cells[c] = true
			_warn(cells.keys(), 0.95, 1.2, {"color": Color(0.55, 0.9, 1.0)}))

func _breath() -> void:
	_stand(3.2)
	var aim := _angle()
	var turn: int = [-1, 1].pick_random()
	for i in 4:
		_after(i * 0.55, func() -> void:
			var from := _from()
			var mid := deg_to_rad(aim + turn * (i * 40.0 - 60.0))
			_warn(_disc(from, 9.0).filter(func(c: Vector2i) -> bool:
				return c != from and absf(angle_difference(Vector2(c - from).angle(), mid)) < deg_to_rad(21.0)), 1.2, 1.5, {"color": Color(0.75, 0.95, 1.0)}))

func _flight() -> void:
	_stand(3.2)
	_hide()
	_after(0.8, func() -> void:
		var at := _at()
		_warn(_disc(at, 2.6), 1.2, 1.8, {"color": Color(0.75, 0.95, 1.0), "landed": func(_h: bool) -> void:
			_move_to(at)
			_show()
			VFX.spawn("heavy_blow", boss.global_position)
			_warn(FinaleFight.ring(at, 3.4, 5.2), 0.9, 1.2, {"color": Color(0.55, 0.9, 1.0)})}))

func _meteors() -> void:
	_stand(1.4)
	for i in 7:
		_after(i * 0.3, func() -> void:
			var at := _at() if i % 3 == 0 else _at() + Vector2i(randi_range(-6, 6), randi_range(-4, 4))
			_warn(_disc(at, 1.5), 1.1, 1.3, {"fx": "fire_explosion_small", "landed": func(_h: bool) -> void: _leave(_disc(at, 1.0), 5.0, 0.3, {"state": "burning", "color": Color(1.0, 0.5, 0.15)})}))

func _gravity() -> void:
	_stand(2.6)
	var player := _player()
	var gap := Grid.cell_of(player) - _from()
	var pull := mini(3, maxi(absi(gap.x), absi(gap.y)) - 2)
	if pull > 0 and not player.stats.invulnerable:
		player.start_dash(pull, 12.0, false, -gap.sign())
	_warn(_disc(_from(), 4.3), 2.0, 2.0, {"color": Color(1.0, 0.7, 0.3), "fx": "fire_explosion_small"})

func _ash_wall() -> void:
	_stand(1.2)
	var way := Vector2(_at() - _from()).normalized()
	var from := _from() - Vector2i((way * 12.0).round())
	var cells := FinaleFight.line(from, _from() + Vector2i((way * 12.0).round()), 0)
	_warn(cells, 1.1, 1.4, {"landed": func(_h: bool) -> void: _leave(cells, 8.0, 0.4, {"state": "burning", "color": Color(1.0, 0.45, 0.2)})})

func _eclipse() -> void:
	_stand(3.9)
	var at := _at()
	var last := at
	for i in 2:
		var spots := _room().filter(func(c: Vector2i) -> bool:
			return Grid.is_walkable(c) and _steps(c, last) in [3, 4, 5] and Grid.has_line_of_sight(last, c))
		var safe: Vector2i = spots.pick_random() if not spots.is_empty() else last
		last = safe
		_after(i * 1.9, func() -> void:
			_warn(_disc(safe, 1.6), 1.8, 0.0, SAFE)
			_warn(_room().filter(func(c: Vector2i) -> bool: return Vector2(c - safe).length() > 1.6), 1.8, 1.6, {"color": Color(0.85, 0.35, 0.2)}))

func _graves() -> void:
	_stand(1.0)
	for wave in 3:
		_after(wave * 0.7, func() -> void:
			var cells := [_at()]
			for i in 7:
				cells.append(_at() + Vector2i(randi_range(-4, 4), randi_range(-3, 3)))
			_warn(cells, 0.9, 0.9, {"color": Color(0.6, 0.35, 0.85), "landed": func(hit: bool) -> void:
				if hit and _player().ailments:
					_player().ailments.root(0.8)}))

func _shadow_swap() -> void:
	_stand(2.0)
	_hide()
	_after(0.6, func() -> void:
		var behind := _at() + Vector2i(Vector2(_at() - _from()).normalized().round()) * 2
		_move_to(behind)
		_show()
		_warn(_disc(_from(), 2.6), 1.1, 1.5, {"color": Color(0.6, 0.35, 0.85)}))

func _leap() -> void:
	_stand(1.6)
	var at := _at()
	_warn(_disc(at, 1.6), 1.1, 1.5, {"fx": "heavy_blow", "landed": func(_h: bool) -> void: _move_to(at)})

func _whirl() -> void:
	_stand(2.4)
	for i in 2:
		_after(i * 0.9, func() -> void: _warn(_disc(_from(), 2.3 + i * 2.0), 1.1 + i * 0.2, 1.2))
