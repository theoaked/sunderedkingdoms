class_name RoadAlly
extends "res://scripts/allies/ally.gd"
## Quem luta ou foge num encontro ao acaso: soldados da patrulha, guardas em
## apuros, o caçador de recompensas, o viajante perseguido. Os inimigos o
## atacam como a qualquer aliado. A conversa usa um RoadActor invisível.

const SIGHT := 6
## Inimigo a mais que isto da rota não desvia a patrulha.
const HEAL_EVERY := 1.0
const WALK := 78.0
## Mais longe que isto, quem segue o jogador corre no passo dele, até montado.
const CATCH_UP := 4

var interact_range := 60.0
var voice: RoadActor
## Pontos da rota; o próximo é o primeiro.
var route: Array[Vector2i] = []
var follows := false
var fights := true

var _heal := 0.0
var _stuck := 0.0

func setup_person(speaker: RoadActor, look: String, level: int, player: Node2D, power := 1.0) -> void:
	voice = speaker
	owner_player = player
	ally_kind = "event"
	display_name = speaker.npc_name
	set_meta("appearance_id", look)
	life_left = INF
	move_speed = WALK
	# O dobro da vida e metade do dano de um bandoleiro do mesmo nível.
	var like := Enemy.stats_at_level("bandit", level)
	max_hp_value = roundi(int(like.hp) * 2.2 * power)
	damage = maxi(2, roundi(int(like.hp) * 0.09 * power))
	defense_value = int(like.defense)

func _ready() -> void:
	super()
	add_to_group("interactable")
	set_meta("resident", "event")
	var visual := VisualScript.new()
	visual.name = "Visual"
	add_child(visual)
	add_child(RoadActor.plate(display_name, Color(0.65, 0.95, 0.7), -42.0))
	voice.ghost = true
	add_child(voice)
	stats.hp_changed.connect(func(_hp: int, _max: int) -> void: queue_redraw())

func _draw() -> void:
	draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 10.0, Color(0.048, 0.026, 0.09, 0.54))
	draw_set_transform(Vector2.ZERO)
	if stats and stats.hp < stats.max_hp:
		draw_rect(Rect2(-17, -29, 34, 5), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(-16, -28, 32.0 * stats.hp / stats.max_hp, 3), Color(0.4, 0.85, 0.4))

func can_interact(_player: Node = null) -> bool:
	return is_alive() and voice.talks and _target == null

func get_interact_label() -> String:
	return voice.get_interact_label()

func interact(player: Node = null) -> void:
	voice.interact(player)

func say(text: String) -> void:
	if not text.is_empty():
		RoadActor.bubble(self, text)

func _choose_target() -> Node2D:
	if not fights:
		return null
	var best: Node2D = null
	var best_d := SIGHT * Grid.TILE * 1.0
	for e: Node in get_tree().get_nodes_in_group("enemy"):
		if not _valid_enemy(e) or Enemy.node_is_calm(e):
			continue
		var d: float = e.global_position.distance_to(global_position)
		if d < best_d:
			best = e
			best_d = d
	return best

func _think(left: float) -> void:
	_target = _choose_target()
	if _target != null:
		var cell := Grid.cell_of(_target)
		if Grid.cell_distance(_mover.cell, cell) <= 1:
			_attack(_target.global_position - global_position)
		else:
			_advance_toward(cell, left)
		return
	if follows:
		var at := Grid.cell_of(owner_player)
		var gap := Grid.cell_distance(_mover.cell, at)
		move_speed = maxf(WALK, owner_player.get_move_speed()) if gap > CATCH_UP else WALK
		if gap > 3:
			_advance_toward(at, left)
		return
	while not route.is_empty() and Grid.cell_distance(_mover.cell, route[0]) <= 1:
		route.pop_front()
		_stuck = 0.0
	if not route.is_empty() and not _advance_toward(route[0], left) and _stuck > 3.5:
		route.pop_front()
		_stuck = 0.0

func _physics_process(delta: float) -> void:
	super(delta)
	if _dying:
		return
	_stuck += delta
	_heal += delta
	if _heal >= HEAL_EVERY:
		_heal = 0.0
		if _target == null and stats.hp < stats.max_hp:
			stats.heal(maxi(1, roundi(stats.max_hp * 0.03)))

func stop() -> void:
	route.clear()

func vanish() -> void:
	if _dying:
		return
	_dying = true
	remove_from_group("ally")
	remove_from_group("interactable")
	Grid.release_all(self)
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.5)
	fade.tween_callback(queue_free)
