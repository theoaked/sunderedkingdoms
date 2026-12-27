class_name RoadActor
extends NPC
## Pessoa de um encontro ao acaso: anda por uma rota de células, fala por
## balões e conversa pelo painel de diálogo. Não ocupa célula, como os
## moradores de town_life.gd. `enemy_id` troca o visual pelo de um mob.
##
## Também serve de voz (invisível) para quem luta, ver road_ally.gd.

signal arrived

const FONT_COLOR := Color(0.953, 0.902, 0.769)
const SCENE := "res://scenes/npcs/npc.tscn"
const WAIT := 1.2

var enemy_id := ""
var interact_range := 60.0
## O encontro (RoadEvent) e o papel nele, lidos pela página de diálogo.
var event: RefCounted
var role := ""
var speed := 60.0
var talks := true
var ghost := false
## Passa por quem está no caminho sem esperar.
var hurried := false

var _route: Array[Vector2i] = []
var _wait := 0.0
var _leaving := false

static func make(of: RefCounted, as_role: String, title: String, look: String, mob := "") -> RoadActor:
	var npc := (load(SCENE) as PackedScene).instantiate()
	npc.set_script(load("res://scripts/world/road_actor.gd"))
	npc.event = of
	npc.role = as_role
	npc.npc_id = "road_" + as_role
	npc.npc_name = title
	npc.dialogue_id = "road_event"
	npc.enemy_id = mob
	npc.set_meta("resident", "event")
	if mob.is_empty():
		npc.set_meta("appearance_id", look)
	return npc

func _ready() -> void:
	super()
	if ghost:
		remove_from_group("npc")
		remove_from_group("interactable")
		hide()
		set_process(false)
		return
	name_label.hide()
	add_child(plate(npc_name, FONT_COLOR, -42.0))

## Letreiro nítido sob a câmera de 2×: letra do dobro, meia escala.
static func plate(text: String, color: Color, y: float) -> Label:
	var tag := Label.new()
	tag.text = text
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = Vector2(-90, y)
	tag.size = Vector2(360, 28)
	tag.scale = Vector2(0.5, 0.5)
	tag.add_theme_font_size_override("font_size", 20)
	tag.add_theme_color_override("font_color", color)
	tag.add_theme_color_override("font_outline_color", Color.BLACK)
	tag.add_theme_constant_override("outline_size", 6)
	return tag

## Balão de fala curto acima de `who`.
static func bubble(who: Node2D, text: String, seconds := 3.2) -> void:
	var old := who.get_node_or_null("Bubble")
	if old:
		old.name = "OldBubble"
		old.queue_free()
	var box := PanelContainer.new()
	box.name = "Bubble"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.scale = Vector2(0.5, 0.5)
	box.z_index = 5
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(0.965, 0.925, 0.8)
	skin.border_color = Color(0.2, 0.12, 0.08)
	skin.set_border_width_all(3)
	skin.set_corner_radius_all(6)
	skin.content_margin_left = 12
	skin.content_margin_right = 12
	skin.content_margin_top = 5
	skin.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", skin)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(0.17, 0.1, 0.07))
	label.add_theme_constant_override("outline_size", 0)
	box.add_child(label)
	who.add_child(box)
	var fit := func() -> void: box.position = Vector2(-box.size.x * 0.25, -48.0 - box.size.y * 0.5)
	box.resized.connect(fit)
	fit.call()
	box.create_tween().tween_callback(box.queue_free).set_delay(seconds)

func say(text: String) -> void:
	if not text.is_empty():
		bubble(self, text)

func can_interact(_player: Node = null) -> bool:
	return talks and visible and not _leaving

func get_cell() -> Vector2i:
	return Grid.world_to_cell(global_position)

func busy() -> bool:
	return not _route.is_empty()

func stop() -> void:
	_route.clear()

## Segue as células dadas, em ordem.
func walk(cells: Array[Vector2i]) -> void:
	_route = cells.duplicate()
	_wait = 0.0

func walk_to(cell: Vector2i) -> void:
	var from := _route[0] if not _route.is_empty() else get_cell()
	var path := Grid.find_path(from, cell, null, true)
	walk(path)

func _process(delta: float) -> void:
	var visual := get_node("Visual")
	if _route.is_empty():
		visual.set_motion(Vector2.ZERO)
		return
	var dest := Grid.cell_to_world(_route[0])
	# Espera quem está no caminho antes de passar por ele.
	if not hurried and position.distance_to(dest) > 20.0 and Grid.is_occupied(_route[0]) and _wait < WAIT:
		_wait += delta
		visual.set_motion(Vector2.ZERO)
		return
	visual.set_motion(position.direction_to(dest) * speed)
	position = position.move_toward(dest, speed * delta)
	if position == dest:
		_wait = 0.0
		_route.pop_front()
		if _route.is_empty():
			arrived.emit()

func vanish() -> void:
	if _leaving:
		return
	_leaving = true
	remove_from_group("interactable")
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.5)
	fade.tween_callback(queue_free)
