class_name QuestEscort
extends "res://scripts/allies/ally.gd"
## Pessoa sob escolta: segue o jogador, não luta, e os inimigos a atacam como
## a qualquer aliado. Usa a aparência de um NPC (`npc` da etapa).

signal lost(why: String)

## Mais longe que isto (viagem, portal, abandono), ela fica para trás.
const LEFT_BEHIND := 34
const QUIET := 8 * 32.0
const HEAL_EVERY := 1.0

var _heal := 0.0
var _gone := false

func setup_guest(step: Dictionary, player: Node2D) -> void:
	owner_player = player
	ally_kind = "escort"
	display_name = String(step.name)
	set_meta("appearance_id", String(step.npc))
	life_left = INF
	move_speed = float(step.get("speed", 150.0))
	var st := player.get_node_or_null("Stats")
	max_hp_value = roundi(maxf(60.0, float(st.max_hp) if st else 100.0) * float(step.get("sturdy", 1.6)))
	defense_value = int(st.defense) if st else 0

func _ready() -> void:
	super()
	var vis := VisualScript.new()
	vis.name = "Visual"
	add_child(vis)
	var tag := Label.new()
	tag.text = display_name
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = Vector2(-70, -46)
	tag.size = Vector2(280, 28)
	tag.scale = Vector2(0.5, 0.5)
	tag.add_theme_font_size_override("font_size", 20)
	tag.add_theme_color_override("font_color", Color(0.65, 0.95, 0.7))
	tag.add_theme_color_override("font_outline_color", Color.BLACK)
	tag.add_theme_constant_override("outline_size", 6)
	add_child(tag)
	stats.hp_changed.connect(func(_hp: int, _max: int) -> void: queue_redraw())
	stats.died.connect(_leave.bind(Lang.t("%s caiu. Volte ao começo para tentar de novo.") % display_name))

func _draw() -> void:
	draw_set_transform(Vector2(0, 11), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 10.0, Color(0.048, 0.026, 0.09, 0.54))
	draw_set_transform(Vector2.ZERO)
	if stats and stats.hp < stats.max_hp:
		draw_rect(Rect2(-17, -31, 34, 5), Color(0, 0, 0, 0.8))
		draw_rect(Rect2(-16, -30, 32.0 * stats.hp / stats.max_hp, 3), Color(0.4, 0.85, 0.4))

func _choose_target() -> Node2D:
	return null

func _think(left: float) -> void:
	if Grid.cell_distance(_mover.cell, Grid.cell_of(owner_player)) > LEFT_BEHIND:
		_leave(Lang.t("%s ficou para trás. Volte ao começo para tentar de novo.") % display_name)
		dismiss()
		return
	super(left)

func _physics_process(delta: float) -> void:
	super(delta)
	_heal += delta
	if _heal >= HEAL_EVERY and is_alive():
		_heal = 0.0
		if stats.hp < stats.max_hp and _choose_near() == null:
			stats.heal(maxi(1, roundi(stats.max_hp * 0.04)))

func _choose_near() -> Node:
	for e: Node2D in get_tree().get_nodes_in_group("enemy"):
		if e.global_position.distance_to(global_position) <= QUIET and not Enemy.node_is_calm(e):
			return e
	return null

func _leave(why: String) -> void:
	if not _gone:
		_gone = true
		lost.emit(why)

## Chegou: some depois de um instante, sem contar como perda.
func arrive() -> void:
	_gone = true
	remove_from_group("ally")
	owner_player = self
	get_tree().create_timer(2.0, false).timeout.connect(dismiss)
