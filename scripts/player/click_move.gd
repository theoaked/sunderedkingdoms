extends Node2D
## Andar com o mouse (opção "Andar com o mouse", só mouse e teclado). Filho
## do jogador, com o nome "ClickMove".
##
##  - Clique no chão anda até lá; segurar segue o cursor.
##  - Clique num inimigo persegue e ataca com o ataque padrão até ele cair
##    ou até outro clique. O alvo usa a mira travada do jogador, então as
##    magias também vão nele.
##  - Clique em pessoa, corpo, baú, porta ou escada vai até lá e interage.
##    Quem persegue sozinho não pisa em aviso de golpe: espera ele cair.
##  - Botão direito ataca na direção do cursor, sem sair do lugar.
##
## WASD, controle e teleporte cancelam. O jogador pergunta a direção de cada
## passo com `next_dir`; aqui só se decide o caminho.

const Pierce := preload("res://scripts/abilities/pierce.gd")
const Form := preload("res://scripts/abilities/transmutation.gd")
const Warnings := preload("res://scripts/combat/ground_warnings.gd")
## Segurar mais que isto (s) deixa de ser clique e passa a seguir o cursor.
const HOLD := 0.3
## O caminho só procura até tantas células: um clique num telhado não pode
## varrer o mundo inteiro.
const REACH := 40
## Folga do caminho em volta do trecho entre o jogador e o destino.
const DETOUR := 10
## Alcance do ataque padrão que não informa o seu (px).
const NEAR := 48.0
## Tempo parado (s) antes de desistir de um caminho bloqueado ou de usar o
## que estava no ponto clicado (a área de uma escada demora um quadro).
const PATIENCE := 0.6
## O clique pega os pés ou o corpo de quem está de pé.
const BODY := Vector2(0, 20)
const RING := Color("ffda87")
## Cantos da célula sob o cursor: chão, bloqueada, inimigo e quem se usa.
const TILE_GROUND := Color(1, 1, 1, 0.38)
const TILE_BLOCKED := Color(1, 1, 1, 0.16)
const TILE_ENEMY := Color(1, 0.42, 0.36, 0.65)
const TILE_USE := Color(1, 0.85, 0.53, 0.65)
const NOWHERE := Vector2i.MAX

var player: Node2D
var _goal := Vector2i.ZERO
var _has_goal := false
var _path: Array[Vector2i] = []
## Inimigo perseguido e se a mira já travou nele.
var _enemy: Node2D
var _marked := false
## Com quem interagir ao chegar, ou o ponto clicado quando ainda não se sabe.
var _friend: Node2D
var _use_at := Vector2.INF
var _held := -1.0
var _stuck := 0.0
var _pulse := 0.0
## Célula que o clique pegaria agora (NOWHERE = nenhuma) e a cor dela.
var _hover := NOWHERE
var _hover_color := TILE_GROUND

static func enabled() -> bool:
	return GameOptions.click_move

func _init(who: Node2D) -> void:
	player = who
	name = "ClickMove"
	top_level = true

func active() -> bool:
	return _has_goal or is_instance_valid(_enemy) or is_instance_valid(_friend)

func cancel() -> void:
	if is_instance_valid(_enemy) and _marked and player.get_locked_target() == _enemy:
		player.release_target_lock()
	_enemy = null
	_marked = false
	_friend = null
	_use_at = Vector2.INF
	_has_goal = false
	_path.clear()
	_held = -1.0
	_stuck = 0.0
	queue_redraw()

# --- Cliques -------------------------------------------------------------------

func press(point: Vector2) -> void:
	cancel()
	var enemy := _enemy_at(point)
	if enemy and not Riding.blocks(player):
		_enemy = enemy
		return
	_friend = _friend_at(point)
	if _friend:
		return
	_held = 0.0
	_use_at = point
	_go(Grid.world_to_cell(point))

## Quem está sendo caçado, ou null.
func prey() -> Node2D:
	return _enemy if is_instance_valid(_enemy) else null

func chase(enemy: Node2D) -> void:
	cancel()
	_enemy = enemy

## Móvel da casa clicado de longe: chega perto e usa.
func use(piece: Node2D, cell: Vector2i) -> void:
	cancel()
	_friend = piece
	_go(cell)

func _go(cell: Vector2i) -> void:
	_goal = cell
	_has_goal = true
	_path.clear()
	_stuck = 0.0

func _friend_at(point: Vector2) -> Node2D:
	var found: Node2D = player.find_interactable_near(point, player.CLICK_PICK_RADIUS)
	return found if found else player.find_interactable_near(point + BODY, player.CLICK_PICK_RADIUS)

## Inimigo vivo sob o ponto, da cabeça aos pés; entre dois, o mais próximo.
func _enemy_at(point: Vector2) -> Node2D:
	var best: Node2D = null
	var nearest := INF
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not enemy is Node2D or not enemy.is_inside_tree() or player._is_dead(enemy):
			continue
		var off: Vector2 = point - enemy.global_position
		var top := NAN
		var visual: Node = enemy.get_node_or_null("Visual")
		if visual and visual.has_method("visual_top"):
			top = visual.visual_top() * enemy.global_scale.y
		if is_nan(top):
			top = -32.0
		var half := maxf(18.0, -top * 0.4)
		if absf(off.x) <= half and off.y >= top - 4.0 and off.y <= 18.0 and off.length() < nearest:
			nearest = off.length()
			best = enemy
	return best

# --- A cada passo ----------------------------------------------------------------

## Direção do próximo passo (ZERO = ficar). Só é chamado entre dois passos.
func next_dir() -> Vector2i:
	if is_instance_valid(_enemy):
		if _in_range():
			_path.clear()
			return Vector2i.ZERO
		var step := _step_to(Grid.cell_of(_enemy))
		if step != Vector2i.ZERO and Warnings.time_left(get_tree(), player.get_cell() + step) < INF:
			_stuck = 0.0
			return Vector2i.ZERO
		return step
	if is_instance_valid(_friend):
		if _close_to(_friend):
			return Vector2i.ZERO
		return _step_to(_goal if _has_goal else Grid.world_to_cell(_friend.global_position))
	if not _has_goal or player.get_cell() == _goal:
		return Vector2i.ZERO
	return _step_to(_goal)

## O passo pedido não saiu: outra criatura entrou no caminho.
func blocked() -> void:
	_path.clear()

func _step_to(goal: Vector2i) -> Vector2i:
	var here: Vector2i = player.get_cell()
	while not _path.is_empty() and _path[0] == here:
		_path.remove_at(0)
	if _path.is_empty() or _path[-1] != goal or absi(_path[0].x - here.x) + absi(_path[0].y - here.y) != 1:
		_path = _route(here, goal)
	return _path[0] - here if not _path.is_empty() else Vector2i.ZERO

## Caminho sem a célula de partida, até o ponto alcançável mais perto do
## destino. Procura num recorte do mapa, não no mundo todo.
func _route(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	to = from + (to - from).clamp(-Vector2i.ONE * REACH, Vector2i.ONE * REACH)
	var area := Rect2i(from, Vector2i.ONE).expand(to).expand(to + Vector2i.ONE).grow(DETOUR)
	var grid := AStarGrid2D.new()
	grid.region = area
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			if cell != from and not Grid.can_enter(cell, player):
				grid.set_point_solid(cell)
	var out: Array[Vector2i] = []
	for cell in grid.get_id_path(from, to, true):
		if cell != from:
			out.append(cell)
	return out

# --- A cada quadro -----------------------------------------------------------------

## Chamado pelo jogador depois do movimento. Devolve true quando o ataque
## padrão deve sair agora.
func tick(delta: float) -> bool:
	_pulse += delta
	if _held >= 0.0:
		_hold(delta)
	if player.is_moving() or player.is_dashing():
		_stuck = 0.0
	elif active():
		_stuck += delta
	if is_instance_valid(_enemy):
		return _hunt()
	_enemy = null
	if is_instance_valid(_friend):
		_visit()
	elif _has_goal:
		_arrive()
	if _has_goal:
		queue_redraw()
	return false

func _hold(delta: float) -> void:
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_held = -1.0
		return
	_held += delta
	var cell := Grid.world_to_cell(player.mouse_world_position())
	if _held >= HOLD and (not _has_goal or cell != _goal):
		_use_at = Vector2.INF
		_go(cell)

func _hunt() -> bool:
	if not _enemy.is_inside_tree() or player._is_dead(_enemy):
		cancel()
		return false
	# A mira travada tem alcance menor que a tela: trava ao chegar perto e
	# aceita a troca de alvo pelo Tab.
	var locked: Node2D = player.get_locked_target()
	if _marked:
		if locked == null:
			cancel()
			return false
		_enemy = locked
	elif player.global_position.distance_to(_enemy.global_position) <= player.LOCK_RANGE and player._on_screen(_enemy):
		player._set_lock_target(_enemy)
		_marked = true
	if _in_range():
		_stuck = 0.0
		return _marked
	if _stuck > PATIENCE * 3.0:
		cancel()
	return false

## O ataque padrão alcança o alvo daqui?
func _in_range() -> bool:
	var cell: Vector2i = Grid.cell_of(_enemy)
	var caster: SpellCaster = player.spell_caster
	var follow := caster.follow_up()
	if not follow.is_empty() and Pierce.reaches(player, SpellDB.get_spell(follow), _enemy):
		return true
	if caster.primary_is_melee():
		if Form.can_pounce(player, _enemy):
			return true
		var reach := 1 if player.Punch.is_punch(caster.get_primary()) else -1
		return cell in player.melee_cells(_enemy.global_position - player.global_position, reach)
	var reach := minf(float(caster.get_primary_spell().get("range", NEAR)), player.LOCK_RANGE) * 0.9
	return player.global_position.distance_to(_enemy.global_position) <= reach \
		and Grid.has_line_of_sight(player.get_cell(), cell)

func _close_to(node: Node2D) -> bool:
	if node.has_method("beside"):
		return node.beside(player)
	var reach: float = player.INTERACT_RANGE
	if node.get("interact_range") != null:
		reach = float(node.get("interact_range"))
	return player.global_position.distance_to(node.global_position) <= reach

func _visit() -> void:
	if player.is_moving():
		return
	if _close_to(_friend):
		var friend := _friend
		cancel()
		if not friend.has_method("can_interact") or friend.can_interact(player) or friend.has_method("beside"):
			player._visual_call("face", [friend.global_position - player.global_position])
			friend.interact(player)
	elif _stuck > PATIENCE:
		cancel()

func _arrive() -> void:
	if player.is_moving():
		return
	# Portas e escadas só aceitam quem já está nelas.
	if _use_at != Vector2.INF and _path.is_empty():
		var friend := _friend_at(_use_at)
		if friend and _close_to(friend):
			cancel()
			friend.interact(player)
			return
	if _stuck > PATIENCE:
		var held := _held
		cancel()
		_held = held

# --- Marcas no chão ------------------------------------------------------------------

func _process(_delta: float) -> void:
	var cell := NOWHERE
	var color := TILE_GROUND
	if player._mouse_walks() and not player.stats.is_dead and get_viewport().gui_get_hovered_control() == null:
		var point: Vector2 = player.mouse_world_position()
		cell = Grid.world_to_cell(point)
		var enemy := _enemy_at(point)
		var friend := _friend_at(point) if enemy == null else null
		if enemy:
			cell = Grid.world_to_cell(enemy.global_position)
			color = TILE_ENEMY
		elif friend:
			cell = Grid.world_to_cell(friend.global_position)
			color = TILE_USE
		elif not Grid.is_walkable(cell):
			color = TILE_BLOCKED
	_show_hover(cell, color)

## Pausado (conversa, menu) o clique não anda: sem marca.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_show_hover(NOWHERE, TILE_GROUND)

func _show_hover(cell: Vector2i, color: Color) -> void:
	if cell != _hover or color != _hover_color:
		_hover = cell
		_hover_color = color
		queue_redraw()

func _draw_hover() -> void:
	var half := Grid.TILE * 0.5 - 2.0
	var arm := 7.0
	var at := Grid.cell_to_world(_hover)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var tip := at + corner * half
		draw_polyline([tip - Vector2(corner.x * arm, 0), tip, tip - Vector2(0, corner.y * arm)], _hover_color, 1.5)

func _draw() -> void:
	if _hover != NOWHERE:
		_draw_hover()
	if not _has_goal or _held >= HOLD:
		return
	var at := Grid.cell_to_world(_goal)
	var size := 11.0 - 3.0 * absf(sin(_pulse * 5.0))
	draw_set_transform(at, 0.0, Vector2(1.0, 0.6))
	draw_arc(Vector2.ZERO, size, 0.0, TAU, 20, Color(RING, 0.85), 2.0)
	draw_circle(Vector2.ZERO, 2.0, RING)
